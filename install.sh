#!/usr/bin/env bash
# ============================================================================
# All-in-One Fresh PC Installer (LazyVim + Kitty + Yazi + Default Terminal)
# Usage:
#   git clone https://github.com/TomasKamarad/nvim.git ~/.config/nvim && ~/.config/nvim/install.sh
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

echo "==> [1/6] Checking system packages..."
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

echo "==> [2/6] Linking Neovim config..."
link_with_backup "$REPO_DIR" "$NVIM_CONFIG_DIR"

echo "==> [3/6] Linking Kitty & Yazi configs..."
link_with_backup "$REPO_DIR/dotfiles/kitty" "$KITTY_CONFIG_DIR"
link_with_backup "$REPO_DIR/dotfiles/yazi" "$YAZI_CONFIG_DIR"

echo "==> [4/6] Setting Kitty as the default terminal (Ctrl+Alt+T)..."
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

echo "==> [5/6] Installing Yazi (if missing) & RPC helper (~/.local/bin/nvim-open)..."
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

echo "==> [6/6] Bootstrapping LazyVim & syncing all plugins..."
nvim --headless "+Lazy! sync" +qa

echo ""
echo "Done! Neovim (LazyVim), Kitty, Yazi, and default terminal are all configured."
