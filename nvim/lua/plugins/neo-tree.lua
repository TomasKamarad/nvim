local function run_git(repo_path, args)
  local cmd = {
    "sh",
    "-c",
    [[
      repo="$1"
      shift
      git_dir="$(git -C "$repo" rev-parse --git-dir 2>/dev/null)"
      if [ -n "$git_dir" ]; then
        case "$git_dir" in
          /*) lock="$git_dir/index.lock" ;;
          *)  lock="$repo/$git_dir/index.lock" ;;
        esac
        for _ in 1 2 3 4 5 6; do
          [ ! -f "$lock" ] && break
          sleep 0.1
        done
      fi
      exec git -C "$repo" "$@"
    ]],
    "_",
    repo_path,
  }
  for _, arg in ipairs(args) do
    table.insert(cmd, arg)
  end
  return vim.fn.system(cmd)
end

return {
  "nvim-neo-tree/neo-tree.nvim",
  lazy = false,
  cmd = "Neotree",
  keys = {
    { "<leader>e", "<cmd>Neotree toggle<cr>", desc = "Toggle Neo-tree (Files / Open / Git)" },
    {
      "<leader>gv",
      function()
        vim.cmd("Neotree focus filesystem left")
        vim.cmd("belowright split")
        vim.cmd("Neotree show git_status current")
      end,
      desc = "Split left sidebar: Files (top) + Git Staging/Commit (bottom)",
    },
  },
  opts = {
    source_selector = {
      winbar = true,
      statusline = false,
      sources = {
        { source = "filesystem", display_name = " 󰉓 Files " },
        { source = "buffers", display_name = " 󰈙 Open " },
        { source = "git_status", display_name = " 󰊢 Git " },
      },
    },
    window = {
      width = 32,
      mappings = {
        -- Yazi-style folder navigation: 'l' expands a folder, 'h' closes it (or parent)
        ["l"] = {
          function(state)
            local node = state.tree:get_node()
            if not node then return end
            if node.type == "directory" and not node:is_expanded() then
              require("neo-tree.sources.filesystem.commands").toggle_node(state)
            end
          end,
          desc = "Expand folder",
        },
        ["h"] = "close_node",
        -- Press 'o' on any file to open it in the main editor without leaving Neo-tree
        ["o"] = {
          function(state)
            local node = state.tree:get_node()
            if not node or not node.path then return end

            if node.type == "file" then
              local tree_win = vim.api.nvim_get_current_win()
              local editor_win = vim.fn.win_getid(vim.fn.winnr("l"))

              if editor_win ~= 0 and editor_win ~= tree_win then
                vim.api.nvim_set_current_win(editor_win)

                -- If a compiled preview terminal is open in the middle pane, detach it cleanly first
                if vim.bo[vim.api.nvim_win_get_buf(editor_win)].buftype == "terminal" then
                  local scratch = vim.api.nvim_create_buf(false, true)
                  vim.bo[scratch].bufhidden = "wipe"
                  vim.api.nvim_win_set_buf(editor_win, scratch)
                end

                local ok, err = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(node.path))
                if not ok and err and not err:match("E325") then
                  vim.notify(err, vim.log.levels.ERROR)
                end

                if vim.api.nvim_win_is_valid(tree_win) then
                  vim.api.nvim_set_current_win(tree_win)
                end
              end

              if _G.refresh_git_graph then
                _G.refresh_git_graph(vim.fn.fnamemodify(node.path, ":h"))
              end
            else
              require("neo-tree.sources.filesystem.commands").toggle_node(state)
              if _G.refresh_git_graph then
                _G.refresh_git_graph(node.path)
              end
            end
          end,
          desc = "Open file in editor without leaving Neo-tree",
        },
      },
    },
    default_component_configs = {
      git_status = {
        symbols = {
          added = "✚",
          modified = "",
          deleted = "✖",
          renamed = "󰁕",
          untracked = "",
          ignored = "",
          unstaged = "󰄱",
          staged = "",
          conflict = "",
        },
      },
    },
    git_status = {
      window = {
        mappings = {
          ["ga"] = function(state)
            local node = state.tree:get_node()
            if not node or not node.path or node.path == state.path then
              vim.notify("Move cursor onto a specific file or subfolder first (or press Shift+A to stage all)", vim.log.levels.WARN)
              return
            end
            local out = run_git(state.path, { "add", "--", node.path })
            if vim.v.shell_error ~= 0 then
              vim.notify("Git add failed:\n" .. out, vim.log.levels.ERROR)
            end
            require("neo-tree.sources.manager").refresh("git_status")
            if _G.refresh_git_graph then _G.refresh_git_graph(state.path) end
          end,
          ["A"] = function(state)
            local out = run_git(state.path, { "add", "-A" })
            if vim.v.shell_error ~= 0 then
              vim.notify("Git add all failed:\n" .. out, vim.log.levels.ERROR)
            end
            require("neo-tree.sources.manager").refresh("git_status")
            if _G.refresh_git_graph then _G.refresh_git_graph(state.path) end
          end,
          ["gu"] = function(state)
            local node = state.tree:get_node()
            if not node or not node.path then return end
            run_git(state.path, { "reset", "HEAD", "--", node.path })
            require("neo-tree.sources.manager").refresh("git_status")
            if _G.refresh_git_graph then _G.refresh_git_graph(state.path) end
          end,
          ["gc"] = function(state)
            vim.ui.input({ prompt = "Commit message: " }, function(msg)
              if msg and msg ~= "" then
                local out = run_git(state.path, { "commit", "-m", msg })
                if vim.v.shell_error ~= 0 then
                  vim.notify("Git commit failed:\n" .. out, vim.log.levels.ERROR)
                else
                  vim.notify(out, vim.log.levels.INFO)
                end
                require("neo-tree.sources.manager").refresh("git_status")
                if _G.refresh_git_graph then _G.refresh_git_graph(state.path) end
              end
            end)
          end,
          ["gp"] = function(state)
            vim.ui.select({ "Yes", "No" }, { prompt = "Push changes to remote?" }, function(choice)
              if choice == "Yes" then
                vim.notify("Pushing to remote...", vim.log.levels.INFO)
                local out = run_git(state.path, { "push" })
                if vim.v.shell_error ~= 0 then
                  vim.notify("Git push failed:\n" .. out, vim.log.levels.ERROR)
                else
                  vim.notify(out ~= "" and out or "Pushed successfully", vim.log.levels.INFO)
                end
                require("neo-tree.sources.manager").refresh("git_status")
                if _G.refresh_git_graph then _G.refresh_git_graph(state.path) end
              end
            end)
          end,
        },
      },
    },
    filesystem = {
      hijack_netrw_behavior = "disabled",
      filtered_items = {
        visible = true,
        hide_dotfiles = false,
        hide_gitignored = false,
      },
    },
  },
}
