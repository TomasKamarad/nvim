-- ============================================================================
-- Academic, Writing, Document Previews & External PDF/Media Handling
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Main Editor Window Helper (for Bufferline clicks & Previews)
-- ----------------------------------------------------------------------------
_G.focus_main_editor_win = function()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local bt = vim.bo[buf].buftype
    local ft = vim.bo[buf].filetype
    local cfg = vim.api.nvim_win_get_config(win)
    if
      cfg.relative == ""
      and (bt == "" or vim.b[buf].is_doc_preview)
      and ft ~= "neo-tree"
      and ft ~= "shallowgit"
      and ft ~= "yazi"
    then
      vim.api.nvim_set_current_win(win)
      return win
    end
  end
end

_G.bufferline_click_main = function(bufnum)
  _G.focus_main_editor_win()
  vim.api.nvim_set_current_buf(bufnum)
end

-- ----------------------------------------------------------------------------
-- 2. Open PDFs, Images & Office Docs Externally via xdg-open
-- ----------------------------------------------------------------------------
vim.api.nvim_create_autocmd("BufReadCmd", {
  pattern = { "*.pdf", "*.png", "*.jpg", "*.jpeg", "*.webp", "*.xlsx", "*.docx", "*.zip" },
  callback = function(ev)
    local file = vim.api.nvim_buf_get_name(ev.buf)
    local alt = vim.fn.bufnr("#")
    vim.fn.jobstart({ "xdg-open", file }, { detach = true })
    vim.schedule(function()
      for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
        vim.api.nvim_win_call(win, function()
          if alt ~= -1 and alt ~= ev.buf and vim.api.nvim_buf_is_valid(alt) then
            vim.api.nvim_win_set_buf(win, alt)
          else
            vim.cmd("enew")
            vim.bo.bufhidden = "wipe"
          end
        end)
      end
      if vim.api.nvim_buf_is_valid(ev.buf) then
        vim.api.nvim_buf_delete(ev.buf, { force = true })
      end
    end)
  end,
})

-- ----------------------------------------------------------------------------
-- 3. Compile & Open Externally (<F6> / <leader>pe)
-- ----------------------------------------------------------------------------
-- Compiles .md (pandoc) or .tex (latexmk/pdflatex) to PDF and opens via xdg-open
_G.export_doc_external = function()
  if _G.focus_main_editor_win then
    _G.focus_main_editor_win()
  end

  local file = vim.fn.expand("%:p")
  local dir = vim.fn.expand("%:p:h")
  local stem = vim.fn.expand("%:p:r")
  local ext = vim.fn.expand("%:e"):lower()

  if ext == "html" or ext == "htm" then
    vim.fn.jobstart({ "xdg-open", file }, { detach = true })
    vim.api.nvim_echo({ { "Opened in browser: " .. vim.fn.expand("%:t"), "MoreMsg" } }, false, {})
    return
  end

  if ext ~= "tex" and ext ~= "md" then
    vim.api.nvim_echo(
      { { "External compile supports .md, .tex, or .html (current: " .. ext .. ")", "WarningMsg" } },
      true,
      {}
    )
    return
  end

  vim.cmd("silent! update")
  local pdf = stem .. ".pdf"
  local compile_cmd

  if ext == "tex" then
    compile_cmd = vim.fn.executable("latexmk") == 1
        and { "latexmk", "-pdf", "-interaction=nonstopmode", "-halt-on-error", file }
      or { "pdflatex", "-interaction=nonstopmode", "-halt-on-error", file }

    if vim.fn.executable(compile_cmd[1]) == 0 then
      vim.api.nvim_echo(
        { { "Missing latexmk/pdflatex! Run: sudo apt install latexmk texlive-latex-base", "ErrorMsg" } },
        true,
        {}
      )
      return
    end
  elseif ext == "md" then
    if vim.fn.executable("pandoc") == 0 then
      vim.api.nvim_echo({ { "Missing pandoc! Run: sudo apt install pandoc", "ErrorMsg" } }, true, {})
      return
    end
    compile_cmd = {
      "pandoc",
      file,
      "-o",
      pdf,
      "--pdf-engine=pdflatex",
      "-V",
      "geometry:margin=2cm",
    }
  end

  vim.api.nvim_echo({ { "Compiling & opening " .. vim.fn.fnamemodify(pdf, ":t") .. "...", "None" } }, false, {})
  vim.fn.jobstart(compile_cmd, {
    cwd = dir,
    on_exit = function(_, code)
      vim.schedule(function()
        if code == 0 and vim.fn.filereadable(pdf) == 1 then
          vim.fn.jobstart({ "xdg-open", pdf }, { detach = true })
          vim.api.nvim_echo({ { "Compiled & opened: " .. vim.fn.fnamemodify(pdf, ":t"), "MoreMsg" } }, false, {})
        else
          vim.api.nvim_echo(
            { { "Compilation failed (exit " .. code .. "). Check .log file.", "ErrorMsg" } },
            true,
            {}
          )
        end
      end)
    end,
  })
end

-- ----------------------------------------------------------------------------
-- 4. Toggle Compiled Preview In-Place (<F5> / <leader>pp)
-- ----------------------------------------------------------------------------
-- Rich + Unicode math for .md, euporie for .ipynb, PDF compile for .tex, browser for .html
_G.toggle_doc_preview = function()
  if vim.bo.buftype == "terminal" and vim.b.is_doc_preview then
    local raw_buf = vim.b.raw_bufnr
    local preview_buf = vim.api.nvim_get_current_buf()
    if raw_buf and vim.api.nvim_buf_is_valid(raw_buf) then
      vim.api.nvim_set_current_buf(raw_buf)
    else
      vim.cmd("bprevious")
    end
    if vim.api.nvim_buf_is_valid(preview_buf) then
      vim.api.nvim_buf_delete(preview_buf, { force = true })
    end
    vim.cmd("redrawtabline")
    return
  end

  if _G.focus_main_editor_win then
    _G.focus_main_editor_win()
  end

  local raw_buf = vim.api.nvim_get_current_buf()
  local file = vim.fn.expand("%:p")
  local ext = vim.fn.expand("%:e"):lower()

  if ext == "md" then
    vim.cmd("silent! update")
    local py_preview = [[
import re, sys

text = open(sys.argv[1], encoding="utf-8").read()

symbols = {
    r"\sum": "∑", r"\prod": "∏", r"\int": "∫", r"\infty": "∞",
    r"\leq": "≤", r"\le": "≤", r"\geq": "≥", r"\ge": "≥",
    r"\neq": "≠", r"\ne": "≠", r"\approx": "≈", r"\equiv": "≡",
    r"\in": "∈", r"\notin": "∉", r"\subset": "⊂", r"\subseteq": "⊆",
    r"\cup": "∪", r"\cap": "∩", r"\forall": "∀", r"\exists": "∃",
    r"\times": "×", r"\cdot": "·", r"\pm": "±", r"\mp": "∓",
    r"\to": "→", r"\rightarrow": "→", r"\leftarrow": "←",
    r"\Rightarrow": "⇒", r"\Leftarrow": "⇐", r"\Leftrightarrow": "⇔",
    r"\alpha": "α", r"\beta": "β", r"\gamma": "γ", r"\delta": "δ",
    r"\epsilon": "ε", r"\varepsilon": "ε", r"\theta": "θ", r"\lambda": "λ",
    r"\mu": "μ", r"\pi": "π", r"\sigma": "σ", r"\tau": "τ",
    r"\phi": "φ", r"\varphi": "φ", r"\omega": "ω",
    r"\Delta": "Δ", r"\Sigma": "Σ", r"\Omega": "Ω",
    r"\mathbb{R}": "ℝ", r"\mathbb{N}": "ℕ", r"\mathbb{Z}": "ℤ",
    r"\quad": "  ", r"\qquad": "    ", r"\,": " ", r"\;": " ",
}
subs = str.maketrans("0123456789+-=()ijnkxt", "₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎ᵢⱼₙₖₓₜ")
sups = str.maketrans("0123456789+-=()nT", "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿᵀ")

def clean_math(s):
    s = re.sub(r"\\begin\{[pb]?matrix\}(.*?)\\end\{[pb]?matrix\}",
               lambda m: "[ " + " ; ".join(" ".join(r.split("&")).strip() for r in m.group(1).strip().split(r"\\")) + " ]",
               s, flags=re.S)
    s = re.sub(r"\\(?:begin|end)\{(?:aligned|align\*?|equation\*?|gather\*?)\}", "", s)
    s = re.sub(r"\\boxed\{([^{}]+)\}", r"[ \1 ]", s)
    s = re.sub(r"\\frac\{([^{}]+)\}\{([^{}]+)\}", r"(\1)/(\2)", s)
    s = re.sub(r"\\\|", "‖", s)
    s = re.sub(r"\\(?:text|mathbf|mathrm|mathit|operatorname)\{([^{}]*)\}", r"\1", s)
    for k, v in symbols.items():
        s = s.replace(k, v)
    s = re.sub(r"_\{([^{}]+)\}", lambda m: m.group(1).translate(subs), s)
    s = re.sub(r"_([0-9ijnkxt])", lambda m: m.group(1).translate(subs), s)
    s = re.sub(r"\^\{([^{}]+)\}", lambda m: m.group(1).translate(sups), s)
    s = re.sub(r"\^([0-9nT])", lambda m: m.group(1).translate(sups), s)
    return s.replace("&", " ").replace(r"\\", "\n").strip()

text = re.sub(r"\$\$(.*?)\$\$", lambda m: "\n```math\n" + clean_math(m.group(1)) + "\n```\n", text, flags=re.S)
text = re.sub(r"\\\[(.*?)\\\]", lambda m: "\n```math\n" + clean_math(m.group(1)) + "\n```\n", text, flags=re.S)
text = re.sub(r"(?<!\$)\$(?!\$)([^\n$]+?)(?<!\$)\$(?!\$)", lambda m: "`" + clean_math(m.group(1)) + "`", text)

try:
    from rich.console import Console
    from rich.markdown import Markdown
    Console().print(Markdown(text))
except ImportError:
    print(text)
]]
    local cmd = {
      "bash",
      "-c",
      string.format("python3 -c %s %s | less -R", vim.fn.shellescape(py_preview), vim.fn.shellescape(file)),
    }

    vim.cmd("enew")
    vim.b.is_doc_preview = true
    vim.b.raw_bufnr = raw_buf
    vim.bo.bufhidden = "wipe"
    vim.fn.termopen(cmd, {
      on_exit = function()
        vim.schedule(function()
          if vim.api.nvim_buf_is_valid(raw_buf) and vim.api.nvim_get_current_buf() ~= raw_buf then
            vim.api.nvim_set_current_buf(raw_buf)
          end
          vim.cmd("redrawtabline")
        end)
      end,
    })
    vim.cmd("redrawtabline")
    vim.cmd("startinsert")
    return
  end

  if ext == "html" or ext == "htm" then
    vim.fn.jobstart({ "xdg-open", file }, { detach = true })
    vim.api.nvim_echo({ { "Opened in browser: " .. vim.fn.expand("%:t"), "MoreMsg" } }, false, {})
    return
  end

  if ext == "tex" then
    _G.export_doc_external()
    return
  end

  if ext ~= "ipynb" then
    vim.api.nvim_echo({ { "Supports .md, .ipynb, .html, or .tex (current: " .. ext .. ")", "WarningMsg" } }, true, {})
    return
  end

  local bin = vim.fn.exepath("euporie-notebook") ~= "" and "euporie-notebook"
    or vim.fn.expand("~/.local/bin/euporie-notebook")
  if vim.fn.executable(bin) == 0 then
    vim.api.nvim_echo({ { "Missing euporie-notebook! Run: pipx install euporie", "ErrorMsg" } }, true, {})
    return
  end

  vim.cmd("enew")
  vim.b.is_doc_preview = true
  vim.b.raw_bufnr = raw_buf
  vim.bo.bufhidden = "wipe"
  vim.fn.termopen({ bin, file }, {
    on_exit = function()
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(raw_buf) and vim.api.nvim_get_current_buf() ~= raw_buf then
          vim.api.nvim_set_current_buf(raw_buf)
        end
        vim.cmd("redrawtabline")
      end)
    end,
  })
  vim.cmd("redrawtabline")
  vim.cmd("startinsert")
end

-- Keymaps for Preview & PDF Export (uses <leader>p* so <leader>m stays instant for Git Metro)
vim.keymap.set({ "n", "i", "t" }, "<F5>", function()
  vim.cmd("stopinsert")
  _G.toggle_doc_preview()
end, { desc = "Toggle In-Editor Compiled Preview" })

vim.keymap.set({ "n", "i", "t" }, "<F6>", function()
  vim.cmd("stopinsert")
  _G.export_doc_external()
end, { desc = "Compile & Open PDF Externally" })

vim.keymap.set("n", "<leader>pp", _G.toggle_doc_preview, { desc = "Toggle Compiled Preview (.md / .ipynb / .tex)" })
vim.keymap.set("n", "<leader>pe", _G.export_doc_external, { desc = "Compile & Open PDF Externally" })

-- ----------------------------------------------------------------------------
-- 5. Plugins: Markdown Render, Nabla Math, Snacks Inline Math & Bufferline Buttons
-- ----------------------------------------------------------------------------
return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    opts = {
      enabled = true,
      latex = { enabled = false },
      code = {
        disable_background = { "latex", "math" },
      },
    },
    keys = {
      { "<leader>pr", "<cmd>RenderMarkdown toggle<cr>", desc = "Toggle Inline Markdown Render" },
    },
  },
  {
    "jbyuki/nabla.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    ft = { "markdown" },
  },
  {
    "folke/snacks.nvim",
    opts = {
      image = {
        enabled = true,
        doc = {
          enabled = true,
          inline = true, -- Renders math directly inline in the editor
          float = true, -- Shows floating rendered math when cursor is on a formula
        },
      },
    },
  },
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      opts.options = opts.options or {}
      opts.options.left_mouse_command = "lua _G.bufferline_click_main(%d)"

      opts.options.custom_filter = function(buf_number)
        local bt = vim.bo[buf_number].buftype
        if bt == "terminal" and not vim.b[buf_number].is_doc_preview then
          return false
        end
        return true
      end

      opts.options.custom_areas = {
        right = function()
          local is_preview = vim.b.is_doc_preview or vim.b.md_rendered
          local f5_label = is_preview and " [ 󰈉 Raw (F5) ] " or " [ 󰈈 Preview (F5) ] "
          return {
            {
              text = "%@v:lua.toggle_doc_preview@" .. f5_label .. "%X",
              fg = "#7aa2f7",
              bg = "#1f2335",
            },
            {
              text = "%@v:lua.export_doc_external@ [ 󰈦 PDF (F6) ] %X",
              fg = "#9ece6a",
              bg = "#1f2335",
            },
          }
        end,
      }
    end,
  },
}
