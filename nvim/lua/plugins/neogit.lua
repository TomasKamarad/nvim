return {
  {
    "NeogitOrg/neogit",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "sindrets/diffview.nvim",
    },
    keys = {
      { "<leader>gg", "<cmd>Neogit<cr>", desc = "Open Neogit (status, branches & commits)" },
      { "<leader>gh", "<cmd>DiffviewFileHistory %<cr>", desc = "Current file Git history" },
    },
    opts = {
      kind = "tab",
    },
  },
}
