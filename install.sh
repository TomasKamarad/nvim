#!/usr/bin/env bash
# ============================================================================
# One-Step Fresh PC Installer for this LazyVim Configuration
# Usage:
#   git clone <your-repo-url> ~/.config/nvim && ~/.config/nvim/install.sh
# ============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NVIM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
LOCAL_BIN_DIR="$HOME/.local/bin"

echo "==> [1/4] Checking system dependencies..."
if command -v apt-get >/dev/null 2>&1; then
  MISSING=()
  for pkg in git curl unzip ripgrep fd-find xdg-utils pandoc python3-rich; do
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
  echo "    Non-Debian system detected — please ensure git, ripgrep, fd, pandoc, and xdg-open are installed."
fi

if ! command -v nvim >/dev/null 2>&1; then
  echo "ERROR: Neovim is not installed. Please install Neovim >= 0.11 first, then re-run ./install.sh."
  exit 1
fi

echo "==> [2/4] Linking Neovim config to $NVIM_CONFIG_DIR..."
if [ "$REPO_DIR" != "$NVIM_CONFIG_DIR" ]; then
  if [ -e "$NVIM_CONFIG_DIR" ] && [ ! -L "$NVIM_CONFIG_DIR" ]; then
    BACKUP="${NVIM_CONFIG_DIR}.bak.$(date +%Y%m%d%H%M%S)"
    echo "    Backing up existing config to $BACKUP"
    mv "$NVIM_CONFIG_DIR" "$BACKUP"
  fi
  mkdir -p "$(dirname "$NVIM_CONFIG_DIR")"
  ln -sfn "$REPO_DIR" "$NVIM_CONFIG_DIR"
else
  echo "    Already located at $NVIM_CONFIG_DIR."
fi

echo "==> [3/4] Installing Yazi RPC helper (~/.local/bin/nvim-open)..."
mkdir -p "$LOCAL_BIN_DIR"
cp "$REPO_DIR/scripts/nvim-open" "$LOCAL_BIN_DIR/nvim-open"
chmod +x "$LOCAL_BIN_DIR/nvim-open"

echo "==> [4/4] Bootstrapping LazyVim & syncing all plugins..."
nvim --headless "+Lazy! sync" +qa

echo ""
echo "Done! Your LazyVim setup is ready. Run 'nvim' to start."
