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
| apt: `gcc g++ make ripgrep fd-find fzf tmux imagemagick python3-venv` … | C compiler for parsers, Telescope search, tmux-sessionizer, inline plots, Mason's PyPI tools |
| Neovim nightly → `~/.local/opt/nvim` | the config uses 0.12+ APIs (skipped if your `nvim` is new enough) |
| Node.js LTS → `~/.local/opt/node` | Mason's npm-based servers (skipped if `node` exists) |
| `tree-sitter` CLI → `~/.local/bin` | nvim-treesitter builds parsers with it |
| `uv`, `jupytext`, `~/.local/share/nvim/python-host` | Jupyter notebooks in Neovim (molten-nvim + jupytext) |
| plugins (pinned by `nvim/lazy-lock.json`), treesitter parsers, Mason LSPs/formatters | everything Neovim loads |

It links `~/.config/{nvim,tmux,ghostty,starship.toml}` to this repo (existing ones are moved to `*.bak.<date>`).

Not installed by the script: Ghostty (needed for inline plots) and Starship. It prints how to get them if they're missing.

## Notebooks

Open any `.ipynb` (or a `.py` with `# %%` cells). In a project, `uv add --dev ipykernel` once, then:

| Keys | |
|---|---|
| `Space j i` | start kernel (uses the project's `.venv`) |
| `Space j r` / `Space j n` | run cell / run and go to next |
| `Space j a` | run all |
| `Space j c` | new cell below |
| `]j` / `[j` | next / previous cell |
| `Space j o` / `j h` / `j d` | open / hide / delete output |
| `Space j x` / `Space j R` | interrupt / restart kernel |
