#!/usr/bin/env bash
# Set up this config on a new machine:
#   git clone https://github.com/thanachotpat26-cloud/my_config.git ~/My_awesom_config
#   ~/My_awesom_config/install.sh
#
# Safe to re-run: everything already installed is skipped.
# Needs sudo only for the apt packages (Debian/Ubuntu). Everything else goes into ~/.local.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
OPT="$HOME/.local/opt"
mkdir -p "$BIN" "$OPT" "$HOME/.config"
export PATH="$BIN:$PATH"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
# version_ge A B: true if version A >= B
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

case "$(uname -m)" in
  x86_64) NVIM_ARCH=x86_64 TS_ARCH=x64 ;;
  aarch64 | arm64) NVIM_ARCH=arm64 TS_ARCH=arm64 ;;
  *) echo "Unsupported CPU: $(uname -m)" >&2; exit 1 ;;
esac

# ---------------------------------------------------------------------------
step "System packages"
# gcc/g++/make/libc6-dev: build treesitter parsers, telescope-fzf-native, foam-language-server
# python3-venv: Mason installs some tools from PyPI (Node comes from nodejs.org below, not apt:
#   apt's npm drags in ~340 node-* packages)
# ripgrep/fd: Telescope; fzf: tmux-sessionizer
PKGS=(git curl tar gzip xz-utils unzip gcc g++ make libc6-dev ripgrep fd-find fzf tmux python3 python3-venv)
if have apt-get; then
  sudo apt-get update -qq
  sudo apt-get install -y -qq --no-install-recommends "${PKGS[@]}"
else
  note "No apt here. Install these with your package manager, then re-run:"
  note "${PKGS[*]}"
  for c in git curl make cc rg; do have "$c" || { echo "missing: $c" >&2; exit 1; }; done
fi
# Debian/Ubuntu name fd "fdfind"
if ! have fd && have fdfind; then ln -sf "$(command -v fdfind)" "$BIN/fd"; fi

# ---------------------------------------------------------------------------
step "Neovim (nightly: the config uses 0.12+ APIs)"
nvim_ok() { have nvim && nvim --headless -c 'lua io.stdout:write(vim.hl and vim.hl.hl_op and "ok" or "no")' -c 'qa!' 2>/dev/null | grep -q ok; }
if nvim_ok; then
  note "already installed: $(nvim --version | head -1)"
else
  tmp="$(mktemp -d)"
  curl -fsSL "https://github.com/neovim/neovim/releases/download/nightly/nvim-linux-${NVIM_ARCH}.tar.gz" | tar -xz -C "$tmp"
  rm -rf "$OPT/nvim" && mv "$tmp/nvim-linux-${NVIM_ARCH}" "$OPT/nvim" && rm -rf "$tmp"
  ln -sf "$OPT/nvim/bin/nvim" "$BIN/nvim"
  note "installed $("$BIN/nvim" --version | head -1) -> $BIN/nvim"
fi

# ---------------------------------------------------------------------------
step "Node.js (Mason installs pyright, bash-language-server, prettierd... with npm)"
if have node && have npm; then
  note "already installed: node $(node --version)"
else
  ver="$(curl -fsSL https://nodejs.org/dist/index.json |
    python3 -c 'import json, sys; print(next(r["version"] for r in json.load(sys.stdin) if r["lts"]))')"
  tmp="$(mktemp -d)"
  curl -fsSL "https://nodejs.org/dist/$ver/node-$ver-linux-$TS_ARCH.tar.xz" | tar -xJ -C "$tmp"
  rm -rf "$OPT/node" && mv "$tmp/node-$ver-linux-$TS_ARCH" "$OPT/node" && rm -rf "$tmp"
  for b in node npm npx; do ln -sf "$OPT/node/bin/$b" "$BIN/$b"; done
  note "installed node $ver -> $OPT/node"
fi

# ---------------------------------------------------------------------------
step "tree-sitter CLI (nvim-treesitter builds parsers with it)"
ts_version() { tree-sitter --version 2>/dev/null | awk '{print $2}'; }
if have tree-sitter && version_ge "$(ts_version)" 0.26.1; then
  note "already installed: tree-sitter $(ts_version)"
else
  curl -fsSL "https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-${TS_ARCH}.gz" |
    gunzip >"$BIN/tree-sitter"
  chmod +x "$BIN/tree-sitter"
  note "installed tree-sitter $("$BIN/tree-sitter" --version | awk '{print $2}')"
fi

# ---------------------------------------------------------------------------
step "uv (installs JupyterLab below)"
have uv || curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh

# ---------------------------------------------------------------------------
step "Link configs into ~/.config"
for name in nvim tmux ghostty starship.toml; do
  src="$REPO/$name" dst="$HOME/.config/$name"
  [ -e "$src" ] || continue
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
    note "$dst ok"
    continue
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    backup="$dst.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dst" "$backup"
    note "moved old $dst -> $backup"
  fi
  ln -s "$src" "$dst"
  note "$dst -> $src"
done

# ---------------------------------------------------------------------------
step "Neovim plugins (versions pinned by lazy-lock.json)"
nvim --headless '+Lazy! restore' +qa

step "Treesitter parsers"
nvim --headless '+lua vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })' +qa

step "Language servers and formatters (Mason)"
nvim --headless +MasonToolsInstallSync +qa

# ---------------------------------------------------------------------------
# after Mason: JupyterLab's language server is Mason's Pyright
step "JupyterLab (self-hosted at http://localhost:8888, Pyright via jupyterlab-lsp)"
uv tool install --quiet jupyterlab --with ipykernel --with jupyterlab-lsp
settings="$(uv tool dir)/jupyterlab/share/jupyter/lab/settings"
mkdir -p "$settings" "$HOME/.jupyter" "$HOME/.config/systemd/user"
ln -sf "$REPO/jupyter/overrides.json" "$settings/overrides.json"
ln -sf "$REPO/jupyter/jupyter_server_config.py" "$HOME/.jupyter/jupyter_server_config.py"
ln -sf "$REPO/jupyter/jupyter-add-project" "$BIN/jupyter-add-project"
"$BIN/jupyter-add-project" --refresh >/dev/null
if [ ! -f "$HOME/.jupyter/token.env" ]; then # login token, private to this machine
  (umask 077 && echo "JUPYTER_TOKEN=$(python3 -c 'import secrets; print(secrets.token_hex(24))')" >"$HOME/.jupyter/token.env")
fi
ln -sf "$REPO/jupyter/jupyter-lab.service" "$HOME/.config/systemd/user/jupyter-lab.service"
if systemctl --user daemon-reload 2>/dev/null; then
  systemctl --user enable jupyter-lab.service
  systemctl --user restart jupyter-lab.service
  note "open: http://localhost:8888/lab?token=$(cut -d= -f2 "$HOME/.jupyter/token.env")"
else
  note "no systemd user session: start it with  env \$(cat ~/.jupyter/token.env) jupyter-lab --no-browser"
fi

# ---------------------------------------------------------------------------
step "Done"
grep -qs '.local/bin' "$HOME/.profile" "$HOME/.bashrc" "$HOME/.zshrc" ||
  note "Add ~/.local/bin to your PATH:  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc"
have ghostty || note "Optional: install the Ghostty terminal: https://ghostty.org/download"
have starship || note "Optional: install the Starship prompt: curl -sS https://starship.rs/install.sh | sh"
note "Open nvim and you're good to go."
note "Notebooks: JupyterLab at http://localhost:8888. In each project, once: jupyter-add-project"
