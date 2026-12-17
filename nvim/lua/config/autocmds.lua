-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Make the active/selected panel transparent (see-through via Kitty) while keeping inactive panels shaded
local function apply_active_panel_transparency()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local nc = vim.api.nvim_get_hl(0, { name = "NormalNC", link = false })
  local inactive_bg = nc.bg or normal.bg or 0x1f2335

  -- Active window: transparent background so Kitty's see-through shows through
  vim.api.nvim_set_hl(0, "Normal", { fg = normal.fg, bg = "NONE" })
  vim.api.nvim_set_hl(0, "SignColumn", { bg = "NONE" })
  vim.api.nvim_set_hl(0, "EndOfBuffer", { bg = "NONE" })

  -- Inactive windows: keep solid shaded background so the active panel stands out
  vim.api.nvim_set_hl(0, "NormalNC", { fg = nc.fg or normal.fg, bg = inactive_bg })
end

vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, {
  callback = apply_active_panel_transparency,
})
apply_active_panel_transparency()
