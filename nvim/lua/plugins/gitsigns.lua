return {
  "lewis6991/gitsigns.nvim",
  opts = {
    current_line_blame = true,
    current_line_blame_opts = {
      delay = 300,
      virt_text_pos = "eol",
    },
    current_line_blame_formatter = "  <author>, <author_time:%Y-%m-%d> • <summary>",
  },
  keys = {
    {
      "<leader>ghi",
      function()
        local gs = require("gitsigns")
        gs.toggle_deleted()
        gs.toggle_linehl()
        gs.toggle_word_diff()
      end,
      desc = "Toggle Inline Red/Green Diff",
    },
  },
}
