#!/usr/bin/env bash
# ============================================================================
# All-in-One Fresh PC Installer (LazyVim + Kitty + Yazi + Firefox + GNOME)
# Usage:
#   git clone https://github.com/TomasKamarad/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
# ============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
NVIM_CONFIG_DIR="$CONFIG_DIR/nvim"
KITTY_CONFIG_DIR="$CONFIG_DIR/kitty"
YAZI_CONFIG_DIR="$CONFIG_DIR/yazi"
LOCAL_BIN_DIR="$HOME/.local/bin"

link_with_backup() {
  local src="$1"
  local dst="$2"
  if [ "$src" = "$dst" ]; then
    return
  fi
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
    echo "    Backing up existing $dst -> $backup"
    mv "$dst" "$backup"
  fi
  mkdir -p "$(dirname "$dst")"
  ln -sfn "$src" "$dst"
}

echo "==> [1/8] Checking system packages..."
if command -v apt-get >/dev/null 2>&1; then
  MISSING=()
  for pkg in git curl unzip ripgrep fd-find xdg-utils pandoc python3-rich kitty; do
    if ! dpkg -s "$pkg" >/dev/null 2>&1; then
      MISSING+=("$pkg")
    fi
  done
  if [ "${#MISSING[@]}" -gt 0 ]; then
    echo "    Installing missing packages: ${MISSING[*]}"
    sudo apt-get update -qq
    sudo apt-get install -y "${MISSING[@]}"
  else
    echo "    All core apt packages already installed."
  fi
else
  echo "    Non-Debian system detected — please ensure git, ripgrep, fd, pandoc, kitty, and xdg-open are installed."
fi

if ! command -v nvim >/dev/null 2>&1; then
  echo "ERROR: Neovim is not installed. Please install Neovim >= 0.11 first, then re-run ./install.sh."
  exit 1
fi

echo "==> [2/8] Linking Neovim config..."
link_with_backup "$REPO_DIR/nvim" "$NVIM_CONFIG_DIR"

echo "==> [3/8] Linking Kitty & Yazi configs..."
link_with_backup "$REPO_DIR/kitty" "$KITTY_CONFIG_DIR"
link_with_backup "$REPO_DIR/yazi" "$YAZI_CONFIG_DIR"

echo "==> [4/8] Setting Kitty as the default terminal (Ctrl+Alt+T)..."
if command -v kitty >/dev/null 2>&1; then
  KITTY_BIN="$(command -v kitty)"
  if command -v update-alternatives >/dev/null 2>&1; then
    sudo update-alternatives --install /usr/bin/x-terminal-emulator x-terminal-emulator "$KITTY_BIN" 50 >/dev/null 2>&1 || true
    sudo update-alternatives --set x-terminal-emulator "$KITTY_BIN" >/dev/null 2>&1 || true
  fi
  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.default-applications.terminal exec 'kitty' 2>/dev/null || true
    gsettings set org.gnome.desktop.default-applications.terminal exec-arg '' 2>/dev/null || true
  fi
  echo "    Default terminal set to $KITTY_BIN."
fi

echo "==> [5/8] Installing Yazi (if missing) & RPC helper (~/.local/bin/nvim-open)..."
mkdir -p "$LOCAL_BIN_DIR"
if ! command -v yazi >/dev/null 2>&1; then
  echo "    Downloading latest Yazi binary for Linux x86_64..."
  TMP_DIR="$(mktemp -d)"
  YAZI_URL="https://github.com/sxyazi/yazi/releases/latest/download/yazi-x86_64-unknown-linux-gnu.zip"
  if curl -fsSL "$YAZI_URL" -o "$TMP_DIR/yazi.zip" && unzip -q "$TMP_DIR/yazi.zip" -d "$TMP_DIR"; then
    cp "$TMP_DIR"/yazi-*/yazi "$LOCAL_BIN_DIR/yazi"
    cp "$TMP_DIR"/yazi-*/ya "$LOCAL_BIN_DIR/ya"
    chmod +x "$LOCAL_BIN_DIR/yazi" "$LOCAL_BIN_DIR/ya"
    echo "    Installed yazi & ya to $LOCAL_BIN_DIR."
  else
    echo "    WARNING: Could not auto-download yazi. Install manually: https://yazi-rs.github.io/docs/installation"
  fi
  rm -rf "$TMP_DIR"
else
  echo "    yazi already installed."
fi
cp "$REPO_DIR/scripts/nvim-open" "$LOCAL_BIN_DIR/nvim-open"
chmod +x "$LOCAL_BIN_DIR/nvim-open"

echo "==> [6/8] Linking Firefox Catppuccin Mocha theme..."
FF_BASE=""
for candidate in \
  "$HOME/snap/firefox/common/.mozilla/firefox" \
  "$HOME/.mozilla/firefox" \
  "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
  if [ -d "$candidate" ]; then
    FF_BASE="$candidate"
    break
  fi
done
if [ -n "$FF_BASE" ]; then
  FF_PROFILE="$(find "$FF_BASE" -maxdepth 1 -type d \( -name '*.default-release' -o -name '*.default' \) | head -n 1)"
  if [ -n "$FF_PROFILE" ]; then
    link_with_backup "$REPO_DIR/firefox/user.js" "$FF_PROFILE/user.js"
    link_with_backup "$REPO_DIR/firefox/chrome/userChrome.css" "$FF_PROFILE/chrome/userChrome.css"
    link_with_backup "$REPO_DIR/firefox/chrome/userContent.css" "$FF_PROFILE/chrome/userContent.css"
    mkdir -p "$FF_PROFILE/extensions"
    VIMIUM_XPI="$FF_PROFILE/extensions/{d7742d87-e61d-4b78-b8a1-b469842139fa}.xpi"
    if [ ! -f "$VIMIUM_XPI" ]; then
      echo "    Installing Vimium extension for Firefox..."
      curl -fsSL "https://addons.mozilla.org/firefox/downloads/latest/vimium-ff/latest.xpi" -o "$VIMIUM_XPI" || true
    fi
    echo "    Linked Firefox theme & Vimium into $FF_PROFILE."
  else
    echo "    Firefox profile not found yet — open Firefox once, then re-run ./install.sh."
  fi
else
  echo "    Firefox not detected — skipping Firefox theme."
fi

echo "==> [7/8] Installing JetBrainsMono Nerd Font & restoring Ubuntu GNOME settings..."
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
if ! fc-list : family 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
  echo "    Downloading JetBrainsMono Nerd Font..."
  mkdir -p "$FONT_DIR"
  TMP_FONT="$(mktemp --suffix=.zip)"
  if curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" -o "$TMP_FONT"; then
    unzip -oq "$TMP_FONT" -d "$FONT_DIR"
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
    echo "    Installed JetBrainsMono Nerd Font."
  else
    echo "    WARNING: Could not download JetBrainsMono Nerd Font."
  fi
  rm -f "$TMP_FONT"
else
  echo "    JetBrainsMono Nerd Font already installed."
fi
if command -v dconf >/dev/null 2>&1; then
  [ -s "$REPO_DIR/gnome/extensions.dconf" ] && dconf load /org/gnome/shell/extensions/ < "$REPO_DIR/gnome/extensions.dconf" || true
  [ -s "$REPO_DIR/gnome/interface.dconf" ] && dconf load /org/gnome/desktop/interface/ < "$REPO_DIR/gnome/interface.dconf" || true
  [ -s "$REPO_DIR/gnome/wm.dconf" ] && dconf load /org/gnome/desktop/wm/ < "$REPO_DIR/gnome/wm.dconf" || true
  echo "    Loaded GNOME dconf settings (dock, theme, and extension configs)."
fi
if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface font-name 'JetBrainsMono Nerd Font 11' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface document-font-name 'JetBrainsMono Nerd Font 11' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font Mono 11' 2>/dev/null || true
fi
if command -v gnome-extensions >/dev/null 2>&1 && [ -f "$REPO_DIR/gnome/extensions.txt" ]; then
  SHELL_VER="$(gnome-shell --version 2>/dev/null | awk '{print $3}' | cut -d. -f1 || true)"
  FAILED_EXTS=()
  while IFS= read -r ext; do
    [ -z "$ext" ] && continue
    if ! gnome-extensions list | grep -qx "$ext"; then
      echo "    Installing GNOME extension: $ext..."
      EXT_ZIP="$(mktemp --suffix=.zip)"
      if python3 - "$ext" "${SHELL_VER:-46}" "$EXT_ZIP" <<'PY'
import json, sys, urllib.request, urllib.parse
uuid, ver, out = sys.argv[1], sys.argv[2], sys.argv[3]
url = f"https://extensions.gnome.org/extension-info/?uuid={urllib.parse.quote(uuid)}&shell_version={urllib.parse.quote(ver)}"
with urllib.request.urlopen(url, timeout=15) as r:
    info = json.loads(r.read().decode())
dl = info.get("download_url")
if not dl:
    sys.exit(1)
urllib.request.urlretrieve("https://extensions.gnome.org" + dl, out)
PY
      then
        gnome-extensions install --force "$EXT_ZIP" >/dev/null 2>&1 || FAILED_EXTS+=("$ext")
      else
        FAILED_EXTS+=("$ext")
      fi
      rm -f "$EXT_ZIP"
    fi
    gnome-extensions enable "$ext" 2>/dev/null || true
  done < "$REPO_DIR/gnome/extensions.txt"
  if [ "${#FAILED_EXTS[@]}" -gt 0 ]; then
    echo "    Could not auto-install these extensions (built-in or unavailable for this GNOME version):"
    printf "      - %s\n" "${FAILED_EXTS[@]}"
  fi
fi

echo "==> [8/8] Bootstrapping LazyVim & syncing all plugins..."
nvim --headless "+Lazy! sync" +qa

echo ""
echo "Done! Neovim (LazyVim), Kitty, Yazi, Firefox theme, and GNOME settings are all configured."
echo "Tip: Sign into Firefox Sync to restore your Vimium & browser extensions automatically."
