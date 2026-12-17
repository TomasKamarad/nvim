return {
  "nvim-lualine/lualine.nvim",
  opts = function(_, opts)
    -- Cache git user.email per buffer so lualine never lags
    vim.api.nvim_create_autocmd({ "BufEnter", "DirChanged" }, {
      callback = function(args)
        local dir = vim.fn.expand("%:p:h")
        if dir == "" or vim.fn.isdirectory(dir) == 0 then
          return
        end
        local email = vim.fn.systemlist({ "git", "-C", dir, "config", "user.email" })[1]
        vim.b[args.buf].git_user_email = (email and email ~= "") and ("󰀄 " .. email) or ""
      end,
    })

    table.insert(opts.sections.lualine_b, {
      function()
        return vim.b.git_user_email or ""
      end,
      color = { fg = "#7dcfff" },
    })

    -- Remove the clock from the bottom statusline
    opts.sections.lualine_z = {}
  end,
}
