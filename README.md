# my_config

Neovim, tmux, Ghostty and Starship config.

## New machine

```sh
git clone https://github.com/thanachotpat26-cloud/my_config.git ~/My_awesom_config
~/My_awesom_config/install.sh
```

Then open `nvim`. The script is safe to re-run; anything already installed is skipped.

It installs (sudo is only used for the apt packages; the rest goes into `~/.local`):

| What | Why |
|---|---|
| apt: `gcc g++ make ripgrep fd-find fzf tmux python3-venv` … | C compiler for parsers, Telescope search, tmux-sessionizer, Mason's PyPI tools |
| Neovim nightly → `~/.local/opt/nvim` | the config uses 0.12+ APIs (skipped if your `nvim` is new enough) |
| Node.js LTS → `~/.local/opt/node` | Mason's npm-based servers (skipped if `node` exists) |
| `tree-sitter` CLI → `~/.local/bin` | nvim-treesitter builds parsers with it |
| `uv`, JupyterLab (+ user service, token, autocomplete setting) | self-hosted notebooks at http://localhost:8888 |
| plugins (pinned by `nvim/lazy-lock.json`), treesitter parsers, Mason LSPs/formatters | everything Neovim loads |

It links `~/.config/{nvim,tmux,ghostty,starship.toml}` to this repo (existing ones are moved to `*.bak.<date>`).

Not installed by the script: Ghostty and Starship. It prints how to get them if they're missing.

## Notebooks (JupyterLab)

JupyterLab runs as a user service at http://localhost:8888 (localhost only), with completion as you type.
The login token is in `~/.jupyter/token.env` (created per machine, not in this repo). Get the link with:

```sh
echo "http://localhost:8888/lab?token=$(cut -d= -f2 ~/.jupyter/token.env)"
```

To use a project's packages, register its venv as a kernel once, then pick it in the launcher:

```sh
uv add --dev ipykernel && .venv/bin/python -m ipykernel install --user --name <project>
```

Manage the service with `systemctl --user {status,restart,stop} jupyter-lab`. Config: `jupyter/`.
