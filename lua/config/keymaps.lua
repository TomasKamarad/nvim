-- ============================================================================
-- Custom Keymaps & External Integrations (LazyVim)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Inline Completion
-- ----------------------------------------------------------------------------
-- Accept inline ghost suggestion (Copilot native) with Shift+Tab
vim.keymap.set("i", "<S-Tab>", function()
  if not vim.lsp.inline_completion.get() then
    return "<S-Tab>"
  end
end, { expr = true, desc = "Accept inline suggestion" })

-- ----------------------------------------------------------------------------
-- 2. Window Navigation (Alt + h/j/k/l & Alt + Arrows)
-- ----------------------------------------------------------------------------
-- Works across Normal, Insert, and Terminal modes (including inside Yazi/bash)
local nav_keys = {
  { "<A-Left>", "h" },
  { "<A-Down>", "j" },
  { "<A-Up>", "k" },
  { "<A-Right>", "l" },
  { "<A-h>", "h" },
  { "<A-j>", "j" },
  { "<A-k>", "k" },
  { "<A-l>", "l" },
}
for _, map in ipairs(nav_keys) do
  vim.keymap.set("n", map[1], "<C-w>" .. map[2], { silent = true, desc = "Switch window " .. map[2] })
  vim.keymap.set("i", map[1], "<Esc><C-w>" .. map[2], { silent = true, desc = "Switch window " .. map[2] })
  vim.keymap.set("t", map[1], [[<C-\><C-n><C-w>]] .. map[2], { silent = true, desc = "Switch window " .. map[2] })
end

-- Full Zen Zoom / Unzoom on the currently focused panel with Alt + z (via Snacks.zen.zoom)
local function toggle_window_zoom()
  local ok, snacks = pcall(require, "snacks")
  if ok and snacks.zen and snacks.zen.zoom then
    snacks.zen.zoom()
  else
    if vim.t.window_zoomed then
      vim.cmd("wincmd =")
      vim.t.window_zoomed = false
    else
      vim.cmd("wincmd |")
      vim.cmd("wincmd _")
      vim.t.window_zoomed = true
    end
  end
end
vim.keymap.set("n", "<A-z>", toggle_window_zoom, { silent = true, desc = "Toggle Zoom Main Editor Window" })
vim.keymap.set("i", "<A-z>", function()
  vim.cmd("stopinsert")
  toggle_window_zoom()
end, { silent = true, desc = "Toggle Zoom Main Editor Window" })
vim.keymap.set("t", "<A-z>", function()
  vim.cmd("stopinsert")
  toggle_window_zoom()
end, { silent = true, desc = "Toggle Zoom Main Editor Window" })

-- ----------------------------------------------------------------------------
-- 3. Buffer Switching (Ctrl + h / Ctrl + l)
-- ----------------------------------------------------------------------------
-- Disable LazyVim's default Ctrl+h/j/k/l window movement (including terminal mode so Ctrl+j works in bash/ble.sh)
pcall(vim.keymap.del, "n", "<C-j>")
pcall(vim.keymap.del, "n", "<C-k>")
pcall(vim.keymap.del, "t", "<C-h>")
pcall(vim.keymap.del, "t", "<C-j>")
pcall(vim.keymap.del, "t", "<C-k>")
pcall(vim.keymap.del, "t", "<C-l>")
vim.keymap.set("n", "<C-h>", "<cmd>bprevious<cr>", { silent = true, desc = "Prev Buffer" })
vim.keymap.set("n", "<C-l>", "<cmd>bnext<cr>", { silent = true, desc = "Next Buffer" })

-- ----------------------------------------------------------------------------
-- 4. Quick Mode Toggle (Ctrl + `)
-- ----------------------------------------------------------------------------
-- Jump straight to Normal mode from Insert/Visual/Terminal, or enter Insert from Normal
vim.keymap.set("i", "<C-`>", "<Esc>", { silent = true, desc = "Exit Insert to Normal" })
vim.keymap.set("x", "<C-`>", "<Esc>", { silent = true, desc = "Exit Visual to Normal" })
vim.keymap.set("t", "<C-`>", [[<C-\><C-n>]], { silent = true, desc = "Exit Terminal to Normal" })
vim.keymap.set("n", "<C-`>", "i", { silent = true, desc = "Enter Insert Mode" })

-- Toggle Neo-tree (above Git Metro) with <Space>e, and Snacks Explorer with <Space>z (cwd) / <Space>Z (root)
vim.keymap.set("n", "<leader>e", "<cmd>Neotree toggle<cr>", { silent = true, desc = "Toggle Neo-tree (Files / Open / Git)" })
vim.keymap.set("n", "<leader>z", function() Snacks.explorer({ cwd = vim.fn.getcwd() }) end, { silent = true, desc = "Snacks Explorer (cwd)" })
vim.keymap.set("n", "<leader>Z", function() Snacks.explorer() end, { silent = true, desc = "Snacks Explorer (Root Dir)" })

-- ----------------------------------------------------------------------------
-- 5. Yazi RPC Integration (~/.local/bin/nvim-open)
-- ----------------------------------------------------------------------------
-- Called by ~/.local/bin/nvim-open when opening a file from Yazi
_G.open_file_in_editor = function(filepath)
  if not filepath or filepath == "" then return end
  pcall(function()
    for _, t in ipairs(Snacks.terminal.list()) do
      if t:is_floating() then t:hide() end
    end
  end)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    local bt = vim.bo[buf].buftype
    local ft = vim.bo[buf].filetype
    local cfg = vim.api.nvim_win_get_config(win)
    if
      cfg.relative == ""
      and bt == ""
      and ft ~= "neo-tree"
      and ft ~= "shallowgit"
      and ft ~= "snacks_picker_list"
      and ft ~= "snacks_picker_input"
    then
      vim.api.nvim_set_current_win(win)
      local ok, err = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(filepath))
      if not ok and err and not err:match("E325") then
        vim.notify(err, vim.log.levels.ERROR)
      end
      if _G.refresh_git_graph then
        _G.refresh_git_graph(vim.fn.fnamemodify(filepath, ":h"))
      end
      return
    end
  end
end

-- Called by ~/.local/bin/nvim-open when opening a folder from Yazi
_G.open_project_dir = function(dir, _update_bottom_shell)
  if not dir or vim.fn.isdirectory(dir) == 0 then return end
  pcall(function()
    for _, t in ipairs(Snacks.terminal.list()) do
      if t:is_floating() then t:hide() end
    end
  end)

  -- 1. Change Neovim global cwd to target folder
  vim.cmd("cd " .. vim.fn.fnameescape(dir))

  -- 2. Update Neo-tree ONLY if it is already open (do not force-open it when closed)
  pcall(function()
    local manager = require("neo-tree.sources.manager")
    local fs_state = manager.get_state("filesystem")
    local gs_state = manager.get_state("git_status")
    local fs_open = fs_state and fs_state.winid and vim.api.nvim_win_is_valid(fs_state.winid)
    local gs_open = gs_state and gs_state.winid and vim.api.nvim_win_is_valid(gs_state.winid)
    if fs_open or gs_open then
      local active_source = fs_open and "filesystem" or "git_status"
      manager.navigate("filesystem", dir)
      manager.navigate("git_status", dir)
      manager.refresh("git_status")
      require("neo-tree.command").execute({
        action = "show",
        source = active_source,
        position = "left",
        dir = dir,
      })
    end
  end)

  -- 3. Refresh the bottom-left Git Metro panel for the new folder
  if _G.refresh_git_graph then
    _G.refresh_git_graph(dir)
  end
end
