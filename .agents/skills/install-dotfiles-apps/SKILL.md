---
name: install-dotfiles-apps
description: >-
  Repeatable runbook for installing all applications configured in the
  dotfiles_gurren repository (plus zoxide) on Ubuntu/Debian or macOS,
  symlinking dotfiles, and verifying the installation. Use this skill when the
  user asks to bootstrap a machine, install dotfiles dependencies/apps, or set
  up this dotfiles environment.
---

# Install Dotfiles Applications

Use this skill to install every application configured in `dotfiles_gurren`
(along with `zoxide` and the CLI tools wired into Zsh), link the dotfiles, and
verify the setup on either **Ubuntu/Debian** or **macOS**.

## Configured Applications Inventory

| Area | Applications |
| :--- | :--- |
| `config/` apps | `bat`, `fd`, `git` (+ `diff-so-fancy`), `nvim` (Neovim), `ripgrep` (`rg`), `zed`, `zsh` |
| Shell & navigation | `zoxide`, `yazi`, `fzf`, `eza`, `fnm` (Node.js LTS), `pyenv`, `go` |
| Font | JetBrainsMono Nerd Font |
| Optional extras | `tree`, `ranger`, `trash-cli`, `pnpm` (via `corepack`) |

## Step 1: Detect OS and Prepare Repo

Run from the repository root (`/home/lagan/dotfiles_gurren` or wherever cloned):

```sh
uname -s
```

1. Ensure git submodules (used by Zsh plugins under `config/zsh/.packages/`) are initialized:
   ```sh
   git submodule update --init --recursive
   ```
2. Branch to **Step 2A (Ubuntu/Debian)** if `Linux` with `apt-get`, or **Step 2B (macOS)** if `Darwin`.

## Step 2A: Install on Ubuntu / Debian

Run the bundled installer script [install-deps.sh](./scripts/install-deps.sh) (also symlinked at `bin/install-deps.sh`):

```sh
./.agents/skills/install-dotfiles-apps/scripts/install-deps.sh
```

Pass `--extras` if the user also wants the optional aliased tools (`tree`, `ranger`, `trash-cli`, `pnpm`):

```sh
./.agents/skills/install-dotfiles-apps/scripts/install-deps.sh --extras
```

What this handles automatically:
- Installs `zsh`, `git`, `neovim`, `ripgrep`, `fd-find`, `bat`, `fzf`, `eza`, `zoxide`, `golang-go`, Python build deps, and `fontconfig` via `apt-get`.
- Symlinks Ubuntu's `fdfind` → `~/.local/bin/fd` and `batcat` → `~/.local/bin/bat`.
- Installs `diff-so-fancy`, `fnm` (+ Node LTS), `pyenv`, `zed`, `yazi`, and JetBrainsMono Nerd Font.

## Step 2B: Install on macOS (Homebrew)

1. Verify Homebrew is installed (`command -v brew`). If missing, ask the user before running the official Homebrew installer.
2. Install the core configured applications and shell dependencies:
   ```sh
   brew install \
     zsh git diff-so-fancy neovim ripgrep fd bat fzf eza zoxide yazi \
     fnm pyenv go
   brew install --cask zed font-jetbrains-mono-nerd-font
   ```
3. Install Node.js LTS via `fnm`:
   ```sh
   fnm install --lts
   ```
4. If the user wants optional tools or the full macOS app suite (window manager, extra fonts, work CLIs), either install extras:
   ```sh
   brew install tree ranger trash-cli
   ```
   or run `brew bundle install` against [Brewfile](../../../Brewfile).

## Step 3: Symlink Dotfiles

Link `dots/*` to `~/.*` and `config/*` to `~/.config/*` using [makesymlinks](../../../bin/makesymlinks):

```sh
chmod +x ./bin/makesymlinks
./bin/makesymlinks
```

> Note: Existing files in `~` are backed up to `~/.dotfiles_old`. Existing targets in `~/.config/` are left untouched; check for conflicts if any config folder already existed.

## Step 4: Post-Install Setup

1. **Default shell:** If `$SHELL` is not `zsh`, remind the user (or run with their confirmation):
   ```sh
   chsh -s "$(command -v zsh)"
   ```
2. **Neovim plugins & LSPs:** Opening `nvim` bootstraps `lazy.nvim`; run `:MasonInstallAll` inside Neovim to install configured LSPs/formatters.
3. **bat theme cache (optional):** If custom themes in `config/bat/themes` are used, run `bat cache --build`.

## Step 5: Verify Installation

Run a quick check to confirm all required binaries and symlinks are in place:

```sh
PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$HOME/.pyenv/bin:/opt/homebrew/bin:$PATH"
for cmd in zsh git diff-so-fancy nvim rg fd bat fzf eza zoxide yazi fnm pyenv go zed; do
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "OK   %-15s %s\n" "$cmd" "$(command -v "$cmd")"
  else
    printf "MISS %-15s\n" "$cmd"
  fi
done
```

Verify key symlinks and `zoxide` Zsh integration:

```sh
ls -l ~/.zshenv ~/.config/bat ~/.config/fd ~/.config/git ~/.config/nvim ~/.config/ripgrep ~/.config/zed ~/.config/zsh
zsh -ic 'whence -w z'
```

Report any `MISS` items or broken symlinks to the user and resolve them before finishing.
