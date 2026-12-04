# JupyterLab server config (linked to ~/.jupyter/jupyter_server_config.py by ../install.sh).
#
# Language server for notebooks (jupyterlab-lsp): reuse the Pyright that Neovim's Mason
# already installs instead of a second copy. Per-project import resolution comes from
# ~/.config/jupyter-pyright/pyrightconfig.json, written by `jupyter-add-project`.
import os
import shutil
import sys

home = os.path.expanduser("~")
here = os.path.dirname(os.path.realpath(__file__))  # this repo's jupyter/ folder
pyright = f"{home}/.local/share/nvim/mason/packages/pyright/node_modules/pyright/langserver.index.js"
# the service has a minimal PATH: also look where install.sh / fnm put node
node = shutil.which(
    "node",
    path=os.pathsep.join(
        [
            os.environ.get("PATH", ""),
            f"{home}/.local/bin",
            f"{home}/.local/opt/node/bin",
            f"{home}/.local/share/fnm/aliases/default/bin",
        ]
    ),
)

c = get_config()  # noqa: F821 (provided by Jupyter)
c.LanguageServerManager.autodetect = False  # don't scan for every known server at startup
if node and os.path.exists(pyright):
    c.LanguageServerManager.language_servers = {
        "pyright": {
            "version": 2,
            # the proxy gives Pyright a workspace with the per-project config (lsp_workspace_proxy.py)
            "argv": [sys.executable, f"{here}/lsp_workspace_proxy.py", f"{home}/.config/jupyter-pyright",
                     node, pyright, "--stdio"],
            "languages": ["python"],
            "mime_types": ["text/python", "text/x-ipython"],
            "display_name": "pyright",
            # like jupyterlab-lsp's own pyright spec: no shadow copies in ~/.virtual_documents,
            # notebooks are sent under their real path
            "requires_documents_on_disk": False,
        }
    }
