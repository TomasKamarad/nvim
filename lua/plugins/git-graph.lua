local M = {}
M.win = nil
M.buf = nil
M.repo = nil
M.nodes = {}
M.timer = nil
M.job_id = 0
M.mode = "branches" -- "branches" or "history"
M.selected_branch = nil
M.internal_switch = false

local ns = vim.api.nvim_create_namespace("branch_tree_graph")

local function git_async(args, cb)
  vim.system(vim.list_extend({ "git" }, args), { text = true }, function(res)
    vim.schedule(function()
      cb(res.code == 0, res.stdout or "")
    end)
  end)
end

-- Always find the top-middle main editor window (even if it currently holds a compiled Jupyter terminal)
local function get_editor_win()
  local best_win = nil
  local best_score = math.huge

  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    local ft = vim.bo[buf].filetype
    local cfg = vim.api.nvim_win_get_config(win)
    if
      cfg.relative == ""
      and win ~= M.win
      and ft ~= "neo-tree"
      and ft ~= "shallowgit"
      and ft ~= "snacks_picker_list"
      and ft ~= "snacks_picker_input"
    then
      local pos = vim.api.nvim_win_get_position(win)
      local row, col = pos[1], pos[2]
      if col > 0 then
        local score = row * 1000 + col
        if score < best_score then
          best_score = score
          best_win = win
        end
      end
    end
  end

  return best_win
end

-- Open a file path cleanly inside the top-middle editor window (safely handling swap files)
local function open_file_in_editor(filepath)
  local ed = get_editor_win()
  if not ed then return false end

  vim.api.nvim_set_current_win(ed)

  -- If the middle window currently displays a terminal (e.g. compiled Jupyter), switch to a blank buffer first
  -- so :edit does not kill or replace the background terminal buffer
  if vim.bo[vim.api.nvim_win_get_buf(ed)].buftype == "terminal" then
    local scratch = vim.api.nvim_create_buf(false, true)
    vim.bo[scratch].bufhidden = "wipe"
    vim.api.nvim_win_set_buf(ed, scratch)
  end

  local ok, err = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(filepath))
  if not ok and err and not err:match("E325") then
    vim.notify(err, vim.log.levels.ERROR)
  end
  return true
end

local function build_branch_tree(head_branch, head_hash, refs_out, dirty_count)
  local branches = {}
  local seen_names = {}

  for _, line in ipairs(vim.split(refs_out, "\n", { trimempty = true })) do
    local refname, hash, subj = line:match("^([^|]+)|([0-9a-f]+)|(.*)$")
    if refname and hash then
      local short = refname:gsub("^refs/heads/", ""):gsub("^refs/remotes/", "")
      local base_name = short:gsub("^origin/", "")
      if not short:match("/HEAD$") and not seen_names[base_name] then
        seen_names[base_name] = true
        local is_head = (short == head_branch)
        table.insert(branches, {
          name = short,
          hash = hash,
          subject = subj or "",
          is_head = is_head,
          is_root = (base_name == "master" or base_name == "main"),
        })
      end
    end
  end

  table.sort(branches, function(a, b)
    if a.is_head ~= b.is_head then return a.is_head end
    if a.is_root ~= b.is_root then return not a.is_root end
    return a.name < b.name
  end)

  local display = {}
  local nodes = {}
  local head_line = nil

  if dirty_count > 0 then
    table.insert(display, "○ [UNCOMMITTED] " .. dirty_count .. " changed")
    table.insert(display, "│")
  end

  for i, b in ipairs(branches) do
    local is_last = (i == #branches)
    local prefix
    if b.is_head then
      prefix = "★ "
    elseif is_last then
      prefix = "╰─● "
    else
      prefix = "├─● "
    end

    local line_txt = string.format("%s%s (%s) — %s", prefix, b.name, b.hash, b.subject)
    table.insert(display, line_txt)
    local lnum = #display
    nodes[lnum] = {
      kind = "branch",
      hash = b.hash,
      refs = b.name,
      subject = b.subject,
      is_head = b.is_head,
    }
    if b.is_head then head_line = lnum end

    if not is_last then
      table.insert(display, "│")
    end
  end

  if not head_line and head_hash ~= "" then
    table.insert(display, 1, "│")
    table.insert(display, 1, "★ [DETACHED] @" .. head_hash)
    head_line = 1
  end

  return display, nodes, head_line
end

local function build_branch_history(branch_name, head_branch, head_hash, log_out, dirty_count)
  local display = {}
  local nodes = {}
  local focus_line = nil

  local is_active_branch = (branch_name == head_branch or branch_name:gsub("^origin/", "") == head_branch)

  table.insert(display, "← [m] Branches | 󰘬 " .. branch_name)
  table.insert(display, "────────────────────────────")

  if is_active_branch and dirty_count > 0 then
    table.insert(display, "○ [UNCOMMITTED] " .. dirty_count .. " changed")
    table.insert(display, "│")
  end

  local commits = {}
  for _, line in ipairs(vim.split(log_out, "\n", { trimempty = true })) do
    local h, s, rel = line:match("^([0-9a-f]+)|([^|]*)|(.*)$")
    if h then
      table.insert(commits, { hash = h, subject = s or "", rel = rel or "" })
    end
  end

  for i, c in ipairs(commits) do
    local is_head_commit = (c.hash == head_hash)
    local is_tip = (i == 1)
    local is_last = (i == #commits)

    local glyph = is_head_commit and "★" or "●"
    local tag = ""
    if is_tip and is_head_commit then
      tag = " [HEAD • " .. branch_name .. "]"
    elseif is_tip then
      tag = " [" .. branch_name .. "]"
    elseif is_head_commit then
      tag = " [HEAD]"
    end

    local row = string.format("%s %s%s — %s (%s)", glyph, c.hash, tag, c.subject, c.rel)
    table.insert(display, row)
    local lnum = #display
    nodes[lnum] = {
      kind = "commit",
      hash = c.hash,
      refs = branch_name,
      subject = c.subject,
      is_head = is_head_commit,
    }
    if not focus_line then focus_line = lnum end

    if not is_last then
      table.insert(display, "│")
    end
  end

  return display, nodes, focus_line
end

function M.refresh(dir)
  if not dir then
    local ok, manager = pcall(require, "neo-tree.sources.manager")
    if ok then
      local state = manager.get_state("filesystem")
      if state and state.path and state.path ~= "" then
        dir = state.path
      end
    end
  end
  dir = dir or M.repo or vim.fn.getcwd()
  if not M.win or not vim.api.nvim_win_is_valid(M.win) then return end

  M.job_id = M.job_id + 1
  local current_job = M.job_id

  git_async({ "-C", dir, "rev-parse", "--show-toplevel" }, function(ok, root_out)
    if current_job ~= M.job_id or not M.win or not vim.api.nvim_win_is_valid(M.win) then return end

    local git_root = vim.trim(root_out)
    if not ok or git_root == "" then
      M.repo = nil
      M.nodes = {}
      vim.wo[M.win].winbar = " 󰊢 No Git Repo"
      vim.bo[M.buf].modifiable = true
      vim.api.nvim_buf_set_lines(M.buf, 0, -1, false, { " (Not a git repo)" })
      vim.bo[M.buf].modifiable = false
      return
    end

    if M.repo ~= git_root then
      M.mode = "branches"
      M.selected_branch = nil
    end
    M.repo = git_root
    local repo_name = vim.fn.fnamemodify(git_root, ":t")

    git_async({ "-C", git_root, "symbolic-ref", "--short", "HEAD" }, function(b_ok, b_out)
      if current_job ~= M.job_id then return end
      local head_branch = b_ok and vim.trim(b_out) or ""

      git_async({ "-C", git_root, "rev-parse", "--short", "HEAD" }, function(_, h_out)
        if current_job ~= M.job_id then return end
        local head_hash = vim.trim(h_out)

        git_async({ "-C", git_root, "status", "--porcelain" }, function(_, s_out)
          if current_job ~= M.job_id then return end
          local dirty = s_out ~= "" and #vim.split(vim.trim(s_out), "\n") or 0
          local label = head_branch ~= "" and head_branch or ("@" .. head_hash)

          if M.mode == "history" and M.selected_branch then
            git_async({
              "-C", git_root, "log", "-n", "40",
              "--pretty=format:%h|%s|%cr",
              M.selected_branch,
            }, function(l_ok, log_out)
              if current_job ~= M.job_id or not M.win or not vim.api.nvim_win_is_valid(M.win) then return end
              if not l_ok or log_out == "" then
                M.mode = "branches"
                M.refresh(git_root)
                return
              end

              vim.wo[M.win].winbar = string.format(" %s | 󰘬 %s%s", repo_name, M.selected_branch, dirty > 0 and (" ●" .. dirty) or " ✓")
              local display, nodes, focus_line = build_branch_history(M.selected_branch, head_branch, head_hash, log_out, dirty)
              M.nodes = nodes

              vim.bo[M.buf].modifiable = true
              vim.api.nvim_buf_set_lines(M.buf, 0, -1, false, display)
              vim.bo[M.buf].modifiable = false

              vim.api.nvim_buf_clear_namespace(M.buf, ns, 0, -1)
              vim.api.nvim_buf_add_highlight(M.buf, ns, "Comment", 0, 0, -1)
              for lnum, node in pairs(nodes) do
                local hl = node.is_head and "DiagnosticOk" or "DiagnosticInfo"
                vim.api.nvim_buf_add_highlight(M.buf, ns, hl, lnum - 1, 0, -1)
              end
              if focus_line then
                vim.api.nvim_win_set_cursor(M.win, { focus_line, 0 })
              end
            end)
          else
            git_async({
              "-C", git_root, "for-each-ref",
              "--sort=-committerdate",
              "--format=%(refname)|%(objectname:short)|%(subject)",
              "refs/heads", "refs/remotes",
            }, function(_, refs_out)
              if current_job ~= M.job_id or not M.win or not vim.api.nvim_win_is_valid(M.win) then return end

              vim.wo[M.win].winbar = string.format(" %s | 󰘬 %s%s", repo_name, label, dirty > 0 and (" ●" .. dirty) or " ✓")
              local display, nodes, head_line = build_branch_tree(head_branch, head_hash, refs_out, dirty)
              M.nodes = nodes

              vim.bo[M.buf].modifiable = true
              vim.api.nvim_buf_set_lines(M.buf, 0, -1, false, display)
              vim.bo[M.buf].modifiable = false

              vim.api.nvim_buf_clear_namespace(M.buf, ns, 0, -1)
              for lnum, node in pairs(nodes) do
                local hl = node.is_head and "DiagnosticOk" or "DiagnosticInfo"
                vim.api.nvim_buf_add_highlight(M.buf, ns, hl, lnum - 1, 0, -1)
              end
              if head_line then
                vim.api.nvim_win_set_cursor(M.win, { head_line, 0 })
              end
            end)
          end
        end)
      end)
    end)
  end)
end

_G.refresh_git_graph = function(dir)
  M.refresh(dir)
end

function M.setup_buffer()
  if M.buf and vim.api.nvim_buf_is_valid(M.buf) then return end
  M.buf = vim.api.nvim_create_buf(false, true)
  vim.bo[M.buf].buftype = "nofile"
  vim.bo[M.buf].bufhidden = "hide"
  vim.bo[M.buf].swapfile = false
  vim.bo[M.buf].filetype = "shallowgit"

  local function jump_node(step)
    local cur = vim.api.nvim_win_get_cursor(M.win)[1]
    local total = vim.api.nvim_buf_line_count(M.buf)
    local l = cur + step
    while l >= 1 and l <= total do
      if M.nodes[l] then
        vim.api.nvim_win_set_cursor(M.win, { l, 0 })
        return
      end
      l = l + step
    end
  end

  vim.keymap.set({ "n", "x" }, "J", function() jump_node(1) end, { buffer = M.buf, silent = true })
  vim.keymap.set({ "n", "x" }, "K", function() jump_node(-1) end, { buffer = M.buf, silent = true })
  vim.keymap.set("n", "r", function() M.refresh(M.repo) end, { buffer = M.buf, silent = true })

  local function back_to_branches()
    if M.mode == "history" then
      M.mode = "branches"
      M.selected_branch = nil
      M.refresh(M.repo)
    end
  end
  local function close_or_back()
    if M.mode == "history" then
      back_to_branches()
    elseif M.win and vim.api.nvim_win_is_valid(M.win) then
      local ed = get_editor_win()
      vim.api.nvim_win_close(M.win, true)
      M.win = nil
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
      end
    end
  end
  vim.keymap.set("n", "<BS>", back_to_branches, { buffer = M.buf, silent = true })
  vim.keymap.set("n", "q", close_or_back, { buffer = M.buf, silent = true })

  vim.keymap.set("n", "m", function()
    if M.mode == "history" then
      back_to_branches()
      return
    end
    local node = M.nodes[vim.api.nvim_win_get_cursor(M.win)[1]]
    if not node or not M.repo then return end
    M.mode = "history"
    M.selected_branch = node.refs
    M.refresh(M.repo)
  end, { buffer = M.buf, silent = true })

  local function open_diff_popup(title, diff_out)
    local lines = diff_out ~= "" and vim.split(diff_out, "\n") or { "(No changes in " .. title .. ")" }
    local ok, snacks = pcall(require, "snacks")
    if ok and snacks.win then
      local diff_buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(diff_buf, 0, -1, false, lines)
      vim.bo[diff_buf].filetype = "diff"
      vim.bo[diff_buf].modifiable = false
      vim.bo[diff_buf].bufhidden = "wipe"
      snacks.win({
        buf = diff_buf,
        title = " " .. title .. " ",
        title_pos = "center",
        border = "rounded",
        width = 0.85,
        height = 0.85,
        enter = true,
        keys = {
          q = "close",
          ["<Esc>"] = "close",
        },
      })
    else
      local ed = get_editor_win()
      if ed then vim.api.nvim_set_current_win(ed) end
      local diff_buf = vim.api.nvim_create_buf(true, true)
      vim.api.nvim_buf_set_lines(diff_buf, 0, -1, false, lines)
      vim.bo[diff_buf].filetype = "diff"
      if ed then vim.api.nvim_win_set_buf(ed, diff_buf) end
    end
  end

  vim.keymap.set("n", "d", function()
    local node = M.nodes[vim.api.nvim_win_get_cursor(M.win)[1]]
    if not node or not M.repo then return end

    local git_args = (node.kind == "commit")
        and { "-C", M.repo, "show", "--stat", "--patch", node.hash }
        or { "-C", M.repo, "diff", node.hash }

    git_async(git_args, function(_, diff_out)
      local title = (node.kind == "commit")
          and ("Commit " .. node.hash .. " (" .. node.subject .. ")")
          or ("Diff vs " .. node.refs)
      open_diff_popup(title, diff_out)
    end)
  end, { buffer = M.buf, silent = true })

  vim.keymap.set("n", "<CR>", function()
    local node = M.nodes[vim.api.nvim_win_get_cursor(M.win)[1]]
    if not node or not M.repo then return end

    if node.kind == "commit" then
      local branch_target = node.refs:gsub("^origin/", "")
      local choices = {
        "Checkout commit " .. node.hash .. " (detached)",
        "Show commit diff vs parent (d)",
        "Switch to branch " .. branch_target,
      }
      vim.ui.select(choices, { prompt = node.hash .. " — " .. node.subject }, function(_, idx)
        if not idx then return end
        if idx == 2 then
          vim.api.nvim_feedkeys("d", "n", false)
        else
          local target = (idx == 1) and node.hash or branch_target
          git_async({ "-C", M.repo, "checkout", target }, function(_, out)
            vim.notify(out ~= "" and vim.trim(out) or ("Checked out " .. target), vim.log.levels.INFO)
            M.refresh(M.repo)
            pcall(function() require("neo-tree.sources.manager").refresh("git_status") end)
          end)
        end
      end)
    else
      local branch_target = node.refs:gsub("^origin/", "")
      local choices = {
        "Switch branch -> " .. branch_target,
        "Expand branch commit history (m)",
        "Diff vs current working tree (d)",
      }
      vim.ui.select(choices, { prompt = node.refs .. " (" .. node.hash .. ")" }, function(_, idx)
        if not idx then return end
        if idx == 2 then
          vim.api.nvim_feedkeys("m", "n", false)
        elseif idx == 3 then
          vim.api.nvim_feedkeys("d", "n", false)
        else
          git_async({ "-C", M.repo, "checkout", branch_target }, function(_, out)
            vim.notify(out ~= "" and vim.trim(out) or ("Switched to " .. branch_target), vim.log.levels.INFO)
            M.refresh(M.repo)
            pcall(function() require("neo-tree.sources.manager").refresh("git_status") end)
          end)
        end
      end)
    end
  end, { buffer = M.buf, silent = true })

  -- Visual-select two commits/branches (v/V -> j/k or J/K -> <CR> or d) to open Diffview for that exact range
  local function diff_visual_range()
    if not M.repo then return end
    local l1 = vim.fn.line("v")
    local l2 = vim.fn.line(".")
    local start_line = math.min(l1, l2)
    local end_line = math.max(l1, l2)

    -- Exit visual mode cleanly
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)

    local selected = {}
    for l = start_line, end_line do
      if M.nodes[l] and M.nodes[l].hash then
        table.insert(selected, M.nodes[l])
      end
    end

    if #selected < 2 then
      vim.notify("Select at least 2 commits/branches to diff", vim.log.levels.WARN)
      return
    end

    -- Top line in git log is newer, bottom line is older
    local newer = selected[1]
    local older = selected[#selected]
    if newer.hash == older.hash then
      vim.notify("Selected nodes point to the same commit (" .. newer.hash .. ")", vim.log.levels.WARN)
      return
    end

    -- Check if older commit has a parent (~1) so root commits don't error
    git_async({ "-C", M.repo, "rev-parse", "--verify", "--quiet", older.hash .. "~1" }, function(has_parent)
      local range = has_parent and (older.hash .. "~1.." .. newer.hash) or (older.hash .. ".." .. newer.hash)
      git_async({ "-C", M.repo, "diff", "--stat", "--patch", range }, function(_, diff_out)
        open_diff_popup("Diff " .. older.hash .. " → " .. newer.hash, diff_out)
      end)
    end)
  end
  vim.keymap.set("x", "<CR>", diff_visual_range, { buffer = M.buf, silent = true })
  vim.keymap.set("x", "d", diff_visual_range, { buffer = M.buf, silent = true })
end

local function configure_sidebar_win()
  M.setup_buffer()
  vim.api.nvim_win_set_buf(M.win, M.buf)
  vim.wo[M.win].winfixwidth = true
  vim.wo[M.win].winfixheight = true
  vim.wo[M.win].number = false
  vim.wo[M.win].relativenumber = false
  vim.wo[M.win].wrap = false
  vim.wo[M.win].cursorline = true
end

function M.open_sidebar(allow_standalone)
  if M.win and vim.api.nvim_win_is_valid(M.win) then
    M.refresh()
    return
  end
  local prev = vim.api.nvim_get_current_win()
  local opened = false
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "neo-tree" then
      M.internal_switch = true
      vim.api.nvim_set_current_win(win)
      vim.cmd("belowright split")
      M.win = vim.api.nvim_get_current_win()
      vim.cmd("vertical resize 32")
      configure_sidebar_win()
      M.internal_switch = false
      M.refresh()
      opened = true
      break
    end
  end
  if not opened and allow_standalone then
    M.internal_switch = true
    vim.cmd("topleft 32vsplit")
    M.win = vim.api.nvim_get_current_win()
    configure_sidebar_win()
    M.internal_switch = false
    M.refresh()
  end
  if vim.api.nvim_win_is_valid(prev) then vim.api.nvim_set_current_win(prev) end
end

vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.defer_fn(function() M.open_sidebar(false) end, 400)
  end,
})

vim.api.nvim_create_autocmd("DirChanged", {
  callback = function(ev)
    if M.timer then M.timer:stop() end
    M.timer = vim.defer_fn(function() M.refresh(ev.file) end, 250)
  end,
})

-- Intercept <CR> and double-click in Neo-tree so files ALWAYS open in the top-middle pane
vim.api.nvim_create_autocmd("FileType", {
  pattern = "neo-tree",
  callback = function(ev)
    local orig = vim.fn.maparg("<CR>", "n", false, true)
    local function handle_neotree_open()
      local ok, manager = pcall(require, "neo-tree.sources.manager")
      if ok then
        local state = manager.get_state("filesystem")
        if state and state.tree then
          local node = state.tree:get_node()
          if node and node.path then
            if node.type == "directory" then
              vim.defer_fn(function() M.refresh(node.path) end, 150)
            elseif node.type == "file" then
              vim.defer_fn(function() M.refresh(vim.fn.fnamemodify(node.path, ":h")) end, 150)
              if open_file_in_editor(node.path) then
                return
              end
            end
          end
        end
      end

      if orig and orig.callback then
        orig.callback()
      elseif orig and orig.rhs and orig.rhs ~= "" then
        local keys = vim.api.nvim_replace_termcodes(orig.rhs, true, false, true)
        vim.api.nvim_feedkeys(keys, orig.noremap == 1 and "n" or "m", false)
      end
    end

    vim.keymap.set("n", "<CR>", handle_neotree_open, { buffer = ev.buf, silent = true })
    vim.keymap.set("n", "<2-LeftMouse>", handle_neotree_open, { buffer = ev.buf, silent = true })
  end,
})

-- Safety net: if any external plugin loads a stray buffer into M.win, redirect it to the top-middle pane
vim.api.nvim_create_autocmd("BufWinEnter", {
  callback = function(ev)
    if M.internal_switch then return end
    if M.win and vim.api.nvim_win_is_valid(M.win) and vim.api.nvim_get_current_win() == M.win then
      if M.buf and vim.api.nvim_buf_is_valid(M.buf) and ev.buf ~= M.buf then
        local stray_buf = ev.buf
        vim.schedule(function()
          if M.win and vim.api.nvim_win_is_valid(M.win) and M.buf and vim.api.nvim_buf_is_valid(M.buf) then
            M.internal_switch = true
            vim.api.nvim_win_set_buf(M.win, M.buf)
            M.internal_switch = false
          end
          local ed = get_editor_win()
          if ed and vim.api.nvim_buf_is_valid(stray_buf) then
            vim.api.nvim_set_current_win(ed)
            vim.api.nvim_win_set_buf(ed, stray_buf)
          end
        end)
      end
    end
  end,
})

function M.toggle_panel()
  if M.win and vim.api.nvim_win_is_valid(M.win) then
    local ed = get_editor_win()
    vim.api.nvim_win_close(M.win, true)
    M.win = nil
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    return
  end

  local has_neotree = false
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "neo-tree" then
      has_neotree = true
      break
    end
  end

  if not has_neotree then
    pcall(vim.cmd, "Neotree show filesystem left")
  end

  vim.schedule(function()
    M.open_sidebar(true)
    if M.win and vim.api.nvim_win_is_valid(M.win) then
      vim.api.nvim_set_current_win(M.win)
    end
  end)
end

return {
  "nvim-neo-tree/neo-tree.nvim",
  keys = {
    { "<leader>m", function() M.toggle_panel() end, desc = "Toggle Git Metro Panel" },
    { "<leader>gt", function() M.open_sidebar(true) end, desc = "Open/Refresh Branch Tree" },
  },
}
