-- ============================================================================
-- Single Bottom Terminal Toggle (`) Strictly Below Main Editor (Tree PWD)
-- ============================================================================
local function get_tree_pwd()
  local ok, manager = pcall(require, "neo-tree.sources.manager")
  if ok then
    local state = manager.get_state("filesystem")
    if state and state.path and state.path ~= "" and vim.fn.isdirectory(state.path) == 1 then
      return state.path
    end
  end
  return vim.fn.getcwd()
end

local term_buf = nil
local term_win = nil

local function toggle_bottom_terminal()
  -- If open, hide the window while keeping the shell alive in the background
  if term_win and vim.api.nvim_win_is_valid(term_win) then
    vim.api.nvim_win_close(term_win, true)
    term_win = nil
    if _G.focus_main_editor_win then
      _G.focus_main_editor_win()
    end
    return
  end

  -- Lock side panel widths so splitting the middle editor never resizes them
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
    if ft == "neo-tree" or ft == "shallowgit" or ft == "sidekick_terminal" then
      vim.wo[win].winfixwidth = true
    end
  end

  -- Focus the main middle editor so `belowright split` stays strictly inside the middle column
  if _G.focus_main_editor_win then
    _G.focus_main_editor_win()
  end

  vim.cmd("belowright 14split")
  term_win = vim.api.nvim_get_current_win()
  vim.wo[term_win].winfixheight = true
  vim.wo[term_win].number = false
  vim.wo[term_win].relativenumber = false

  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    vim.api.nvim_win_set_buf(term_win, term_buf)
  else
    term_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[term_buf].bufhidden = "hide"
    vim.api.nvim_win_set_buf(term_win, term_buf)
    vim.fn.termopen(vim.o.shell, {
      cwd = get_tree_pwd(),
      env = { NVIM_TERM = "1" },
      on_exit = function()
        term_buf = nil
        term_win = nil
      end,
    })
  end

  vim.cmd("startinsert")
end

return {
  {
    "nvimdev/dashboard-nvim",
    enabled = function()
      return vim.env.NVIM_NO_DASHBOARD ~= "1"
    end,
  },
  {
    "folke/snacks.nvim",
    opts = {
      dashboard = { enabled = false },
      explorer = { replace_netrw = false },
    },
    keys = {
      {
        "`",
        toggle_bottom_terminal,
        mode = { "n" },
        desc = "Toggle Bottom Terminal Below Main Editor",
      },
    },
  },
}
