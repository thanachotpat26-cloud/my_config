"""Relay between jupyterlab-lsp and a language server that sets its workspace folder.

JupyterLab initializes language servers with `workspaceFolders: null`, so Pyright runs without
a workspace and reads no config. This points the `initialize` request at WORKSPACE_DIR, whose
pyrightconfig.json (written by `jupyter-add-project`) maps each project to its .venv, and passes
everything else through byte for byte. The config lives there, not in ~, because a
~/pyrightconfig.json would hijack Neovim's Pyright root detection for every project.

    python lsp_workspace_proxy.py WORKSPACE_DIR <server command...>
"""

import json
import os
import subprocess
import sys
import threading
import urllib.parse


def read_message(stream):
    """Read one LSP message: (raw header bytes, body bytes), or None at EOF."""
    header = b""
    while not header.endswith(b"\r\n\r\n"):
        byte = stream.read(1)
        if not byte:
            return None
        header += byte
    length = 0
    for line in header.split(b"\r\n"):
        if line.lower().startswith(b"content-length:"):
            length = int(line.split(b":", 1)[1])
    return header, stream.read(length)


def fix_initialize(body, workspace_uri):
    try:
        msg = json.loads(body)
    except ValueError:
        return body
    params = msg.get("params") if isinstance(msg, dict) else None
    if msg.get("method") == "initialize" and isinstance(params, dict):
        params["rootUri"] = workspace_uri
        params["workspaceFolders"] = [{"uri": workspace_uri, "name": "jupyter"}]
        return json.dumps(msg).encode()
    return body


def main():
    workspace = os.path.abspath(sys.argv[1])
    os.makedirs(workspace, exist_ok=True)
    workspace_uri = "file://" + urllib.parse.quote(workspace)
    server = subprocess.Popen(sys.argv[2:], stdin=subprocess.PIPE, stdout=subprocess.PIPE)

    def server_to_client():
        while chunk := server.stdout.read1(65536):
            sys.stdout.buffer.write(chunk)
            sys.stdout.buffer.flush()

    threading.Thread(target=server_to_client, daemon=True).start()
    first = True
    while (message := read_message(sys.stdin.buffer)) is not None:
        header, body = message
        if first:  # only the initialize request needs fixing
            first = False
            fixed = fix_initialize(body, workspace_uri)
            if fixed is not body:
                header, body = f"Content-Length: {len(fixed)}\r\n\r\n".encode(), fixed
        server.stdin.write(header + body)
        server.stdin.flush()
    server.stdin.close()
    sys.exit(server.wait())


if __name__ == "__main__":
    main()
