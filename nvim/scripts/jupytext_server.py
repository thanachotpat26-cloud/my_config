"""Long-lived jupytext worker for Neovim (see lua/plugins/notebook.lua).

Starting the `jupytext` CLI costs ~0.2 s per call (mostly importing nbformat/jsonschema),
paid on every notebook open and save. This keeps one process warm and runs the exact same
CLI entry point in-process.

Protocol: one JSON object per line on stdin  {"id": int, "args": [str, ...]}
          one JSON object per line on stdout {"id": int, "code": int, "output": str}
"""

import contextlib
import io
import json
import sys

from jupytext.cli import jupytext

out = sys.stdout  # keep the real stdout for replies; jupytext's own prints get captured

for line in sys.stdin:
    if not line.strip():
        continue
    req = json.loads(line)
    captured = io.StringIO()
    try:
        with contextlib.redirect_stdout(captured), contextlib.redirect_stderr(captured):
            code = jupytext(req["args"]) or 0
    except SystemExit as e:  # argparse errors exit
        code = e.code if isinstance(e.code, int) else 1
    except Exception as e:  # report, keep serving
        captured.write(f"{type(e).__name__}: {e}\n")
        code = 1
    out.write(json.dumps({"id": req["id"], "code": code, "output": captured.getvalue()}) + "\n")
    out.flush()
