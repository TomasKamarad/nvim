# LazyVim Configuration

Personal Neovim setup based on [LazyVim](https://github.com/LazyVim/LazyVim), with custom Git Metro sidebar, Neo-tree Git staging, Neogit, Diffview, Sidekick (`agy`), and Yazi integration.

## Fresh PC One-Step Setup (Neovim + Kitty + Yazi)

On any new machine, run one command:

```bash
git clone https://github.com/TomasKamarad/nvim.git ~/.config/nvim && ~/.config/nvim/install.sh
```

`install.sh` automatically:
1. Installs missing core packages (`git`, `ripgrep`, `fd-find`, `pandoc`, `python3-rich`, `xdg-utils`, `kitty`) on Debian/Ubuntu.
2. Links `~/.config/nvim`, `~/.config/kitty` (`dotfiles/kitty`), and `~/.config/yazi` (`dotfiles/yazi`) — backing up any existing configs.
3. Sets **Kitty** as your default system terminal (`update-alternatives` + GNOME `gsettings`, so `Ctrl+Alt+T` opens Kitty).
4. Installs `~/.local/bin/nvim-open` for Yazi ↔ Neovim RPC integration.
5. Runs `nvim --headless "+Lazy! sync" +qa` to bootstrap LazyVim and install all plugins pinned in `lazy-lock.json`.

---

## Config Structure

| File | Purpose |
| --- | --- |
| `lua/config/keymaps.lua` | Pane navigation (`Alt+hjkl`), buffer switching (`Ctrl+h/l`), `Ctrl+\`` mode toggle, and Yazi RPC sync |
| `lua/plugins/git-graph.lua` | Custom **Git Metro** bottom-left branch & commit tree sidebar (`shallowgit`) |
| `lua/plugins/gitgraph.lua` | `gitgraph.nvim` full side-panel graph + `diffview.nvim` |
| `lua/plugins/neogit.lua` | `neogit` interactive Git status, branches, and commits UI |
| `lua/plugins/neo-tree.lua` | File explorer with `Files / Open / Git` source switcher, `o` background open, and Git stage/commit/push |
| `lua/plugins/academic.lua` | Markdown rendering, inline/floating math preview, `<F5>` compiled preview, `<F6>` PDF export, and external PDF/media opener |
| `lua/plugins/snacks.lua` | Snacks bottom terminal panel (`\``) with Yazi RPC integration |
| `lua/plugins/gitsigns.lua` | Inline git hunks & blame |
| `lua/plugins/sidekick.lua` | `sidekick.nvim` CLI integration (`agy`) |
| `lua/plugins/lualine-git-user.lua` | Lualine git user indicator |
| `lua/plugins/blink.lua` | Completion config |
| `lua/plugins/markdownlint.lua` | Markdown linting config |

---

## Keymaps Reference

> `<Space>` is `<leader>`.

### Navigation & Modes

| Keymap | Mode | Action |
| --- | --- | --- |
| `Alt + h / j / k / l` | Normal, Insert, Terminal | Switch window/panel (works out of Yazi/bash terminals) |
| `Alt + Arrow Keys` | Normal, Insert, Terminal | Switch window/panel |
| `Alt + z` | Normal, Insert, Terminal | Full Zen Zoom / Unzoom on the currently focused panel (press again to restore) |
| `` ` `` | Normal | Toggle **Snacks bottom terminal panel** (supports Yazi RPC reload; press `Ctrl+\`` then `` ` `` to hide) |
| `gcc` | Normal | Toggle comment on the current line (all languages) |
| `gc` | Visual | Toggle comment on the selected lines (all languages) |
| `Ctrl + h` / `Ctrl + l` | Normal | Previous / Next open buffer |
| `Ctrl + \`` | Insert, Visual, Terminal | Jump straight to Normal mode |
| `Ctrl + \`` | Normal | Enter Insert mode |
| `Shift + Tab` | Insert | Accept inline Copilot suggestion |

### Tabs (LazyVim Defaults)

| Keymap | Action |
| --- | --- |
| `<Space><Tab><Tab>` | Open new tab (`:tabnew`) |
| `<Space><Tab>d` | Close current tab |
| `<Space><Tab>]` / `<Space><Tab>[` | Next / Previous tab (or `gt` / `gT`) |
| `<Space><Tab>o` | Close all other tabs |

### Git Metro Sidebar (`lua/plugins/git-graph.lua`)

| Keymap | Where | Action |
| --- | --- | --- |
| `<Space>m` | Global | Toggle full left panel (Neo-tree + Git Metro) |
| `<Space>gt` | Global | Open / refresh Git Metro sidebar |
| `m` | Git Metro | Expand branch commit history / toggle back to branches |
| `J` / `K` | Git Metro (Normal & Visual) | Jump between branch/commit nodes |
| `<Enter>` | Git Metro (Normal) | Action menu (switch branch, checkout commit, expand history, diff) |
| `d` | Git Metro (Normal) | Show diff for selected branch or commit in a **Snacks popup** (`q` / `<Esc>` to close) |
| `v` (or `V`) → `J`/`K` → `<Enter>` (or `d`) | Git Metro (Visual) | Show diff for the selected 2-commit range in a **Snacks popup** (`q` / `<Esc>` to close) |
| `r` | Git Metro | Refresh graph |
| `<BS>` | Git Metro | Back to branches view |
| `q` | Git Metro | Back to branches (in history) / Close sidebar (in branches) |

### Git Graph, Neogit & Diffview

| Keymap | Action |
| --- | --- |
| `<Space>gg` | Open **Neogit** (status, branches & commits) |
| `<Space>gm` | Open `gitgraph.nvim` full side-panel graph |
| `<Space>gd` | Open **Diffview** for current uncommitted changes |
| `<Space>gh` | Open **Diffview** file history for current file |
| `<Space>gq` or `q` (inside Diffview) | Close Diffview and return to main editor |

### Neo-tree File Explorer & Git Staging (`lua/plugins/neo-tree.lua`)

| Keymap | Where | Action |
| --- | --- | --- |
| `<Space>e` | Global | Toggle **Neo-tree** (Files / Open / Git panel above Git Metro) |
| `<Space>z` | Global | Toggle **Snacks Explorer** (current working directory) |
| `<Space>Z` | Global | Toggle **Snacks Explorer** (project root directory) |
| `<Space>gv` | Global | Split left sidebar: Files (top) + Git Staging/Commit (bottom) |
| `>` / `<` | Neo-tree | Cycle between **Files**, **Open**, and **Git** views |
| `o` | Neo-tree | Open file in the main editor tab without leaving Neo-tree |
| `ga` | Neo-tree (Git view) | Stage selected file/folder |
| `A` | Neo-tree (Git view) | Stage all changes (`git add -A`) |
| `gu` | Neo-tree (Git view) | Unstage selected file/folder |
| `gc` | Neo-tree (Git view) | Commit staged changes (prompts for message) |
| `gp` | Neo-tree (Git view) | Push to remote (prompts for confirmation) |

### Academic, Previews & PDFs (`lua/plugins/academic.lua`)

| Keymap | Mode | Action |
| --- | --- | --- |
| `<F5>` or `<Space>pp` | Normal, Insert, Terminal | Toggle in-editor compiled preview (`.md` rich + Unicode math, `.ipynb` via `euporie`, `.tex` PDF, `.html` browser) |
| `<F6>` or `<Space>pe` | Normal, Insert, Terminal | Compile & open PDF externally (`.md` via `pandoc`, `.tex` via `latexmk`/`pdflatex`, `.html` in browser) |
| `<Space>pr` | Normal | Toggle inline `render-markdown.nvim` rendering |
| Opening `.pdf` / `.png` / `.jpg` / `.docx` / `.xlsx` / `.zip` | Neo-tree / Yazi / `:e` | Opens externally via `xdg-open` without collapsing the editor window |
| Top-right Bufferline buttons | Mouse | Clickable `[ Preview (F5) ]` and `[ PDF (F6) ]` buttons |

---

## Yazi Integration

Opening a **folder** in Yazi (via `~/.local/bin/nvim-open`) automatically:
1. Changes Neovim's working directory (`:cd`) to that folder.
2. Switches Neo-tree (`filesystem` and `git_status`) to that folder.
3. Refreshes the Git Metro sidebar for that repository.
*(Sidekick stays running undisturbed; press `<Space>aa` twice if you want to reload it in the new folder.)*

Opening a **file** in Yazi opens it in the main editor pane and refreshes Git Metro for that file's repo.

---

## Harpoon & Telescope (Quick Guide)

### Telescope (Fuzzy Finder)
**What it does:** Instantly searches across your entire project — files, text inside files (live grep), open buffers, git commits, keymaps, and help docs — with a live preview.

| Keymap (LazyVim) | Action |
| --- | --- |
| `<Space><Space>` or `<Space>ff` | Find files in project |
| `<Space>/` or `<Space>sg` | Search text across all files (Live Grep) |
| `<Space>fb` or `<Space>,` | Switch between open buffers |
| `<Space>fr` | Recently opened files |
| `<Space>sk` | Search all keymaps |
| Inside picker: `Ctrl+j` / `Ctrl+k` or `↓`/`↑` | Move selection (`<Enter>` to open, `<Esc>` to close) |

### Harpoon (Quick File Bookmarks)
**What it does:** Lets you pin your 4–5 most frequently edited files to instant slots (`1`, `2`, `3`, `4`...) so you can jump between them with a single shortcut instead of searching or cycling tabs.

| Keymap (LazyVim Harpoon extra) | Action |
| --- | --- |
| `<Space>H` | Pin (harpoon) the current file |
| `<Space>h` | Open the Harpoon quick menu (reorder or delete pinned files with `dd`) |
| `<Space>1` .. `<Space>5` | Jump straight to pinned file 1..5 |

