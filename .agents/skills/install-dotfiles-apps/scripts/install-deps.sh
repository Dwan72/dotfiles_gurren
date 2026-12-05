#!/usr/bin/env sh
# Install dependencies for dotfiles_gurren on Ubuntu/Debian.
# Usage: ./bin/install-deps.sh [--extras]

set -eu

INSTALL_EXTRAS=0
for arg in "$@"; do
  case "$arg" in
    --extras) INSTALL_EXTRAS=1 ;;
    -h|--help)
      echo "Usage: $0 [--extras]"
      echo "  --extras  Also install optional aliased tools (tree, ranger, trash-cli, pnpm)"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

LOCAL_BIN="$HOME/.local/bin"
mkdir -p "$LOCAL_BIN"
PATH="$LOCAL_BIN:$HOME/.local/share/fnm:$HOME/.pyenv/bin:$PATH"
export PATH

echo "==> Updating apt and installing core & required packages..."
sudo apt-get update || echo "Warning: apt-get update reported errors; continuing with available package lists..." >&2
sudo apt-get install -y \
  zsh \
  git \
  neovim \
  ripgrep \
  fd-find \
  bat \
  fzf \
  eza \
  zoxide \
  golang-go \
  build-essential \
  curl \
  unzip \
  tar \
  python3 \
  python3-pip \
  fontconfig \
  libssl-dev \
  zlib1g-dev \
  libbz2-dev \
  libreadline-dev \
  libsqlite3-dev \
  libffi-dev \
  liblzma-dev

# Ubuntu packages fd as `fdfind` and bat as `batcat`
if command -v fdfind >/dev/null 2>&1 && [ ! -e "$LOCAL_BIN/fd" ]; then
  ln -s "$(command -v fdfind)" "$LOCAL_BIN/fd"
fi
if command -v batcat >/dev/null 2>&1 && [ ! -e "$LOCAL_BIN/bat" ]; then
  ln -s "$(command -v batcat)" "$LOCAL_BIN/bat"
fi

echo "==> Installing diff-so-fancy..."
DSF_DIR="$HOME/.local/share/diff-so-fancy"
if [ ! -d "$DSF_DIR" ]; then
  git clone --depth 1 https://github.com/so-fancy/diff-so-fancy.git "$DSF_DIR"
fi
ln -sf "$DSF_DIR/diff-so-fancy" "$LOCAL_BIN/diff-so-fancy"

echo "==> Installing fnm (Fast Node Manager) and Node.js LTS..."
if ! command -v fnm >/dev/null 2>&1; then
  curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell
fi
if command -v fnm >/dev/null 2>&1; then
  fnm install --lts
fi

echo "==> Installing pyenv..."
if [ ! -d "$HOME/.pyenv" ]; then
  curl -fsSL https://pyenv.run | bash
fi

echo "==> Installing Zed..."
if ! command -v zed >/dev/null 2>&1; then
  curl -f https://zed.dev/install.sh | sh
fi

echo "==> Installing Yazi..."
if ! command -v yazi >/dev/null 2>&1; then
  YAZI_ARCH="$(uname -m)"
  case "$YAZI_ARCH" in
    x86_64|aarch64)
      TMP_DIR="$(mktemp -d /tmp/yazi.XXXXXX)"
      curl -fsSL -o "$TMP_DIR/yazi.zip" \
        "https://github.com/sxyazi/yazi/releases/latest/download/yazi-${YAZI_ARCH}-unknown-linux-gnu.zip"
      unzip -qo "$TMP_DIR/yazi.zip" -d "$TMP_DIR"
      install -m 755 "$TMP_DIR/yazi-${YAZI_ARCH}-unknown-linux-gnu/yazi" "$LOCAL_BIN/yazi"
      install -m 755 "$TMP_DIR/yazi-${YAZI_ARCH}-unknown-linux-gnu/ya" "$LOCAL_BIN/ya"
      rm -rf "$TMP_DIR"
      ;;
    *)
      echo "Warning: unsupported arch '$YAZI_ARCH' for prebuilt yazi binary; skipping." >&2
      ;;
  esac
fi

echo "==> Installing JetBrainsMono Nerd Font..."
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
if [ ! -d "$FONT_DIR" ]; then
  mkdir -p "$FONT_DIR"
  TMP_ZIP="$(mktemp /tmp/JetBrainsMono.XXXXXX.zip)"
  curl -fsSL -o "$TMP_ZIP" \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
  unzip -qo "$TMP_ZIP" -d "$FONT_DIR"
  rm -f "$TMP_ZIP"
  fc-cache -f "$HOME/.local/share/fonts"
fi

if [ "$INSTALL_EXTRAS" -eq 1 ]; then
  echo "==> Installing optional tools..."
  sudo apt-get install -y tree ranger trash-cli
  if command -v fnm >/dev/null 2>&1; then
    fnm exec --using=lts-latest corepack enable || true
  fi
fi

echo ""
echo "Done! Next steps:"
echo "  1. Run ./bin/makesymlinks to link your dotfiles"
echo "  2. Set zsh as your default shell: chsh -s \"\$(command -v zsh)\""
echo "  3. Set your terminal font to 'JetBrainsMono Nerd Font'"
echo "  4. Open nvim and run :MasonInstallAll to install LSPs"
