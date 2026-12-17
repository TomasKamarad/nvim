return {
  "saghen/blink.cmp",
  opts = {
    keymap = {
      preset = "default",
      ["<CR>"] = { "fallback" }, -- Plain Enter inserts a newline
      ["<Tab>"] = { "fallback" }, -- Plain Tab indents
      ["<S-Tab>"] = { "fallback" }, -- Prevents blink.cmp from hijacking Shift+Tab
      ["<S-CR>"] = { "select_and_accept", "fallback" }, -- Shift+Enter accepts popup item
    },
  },
}
