"""Run the release smoke test against an isolated HTTP server."""
import os
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

import app

with tempfile.TemporaryDirectory() as folder:
    app.DB = str(Path(folder) / "test.db")
    app.init()
    with app.ThreadingHTTPServer(("127.0.0.1", 0), app.Handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            subprocess.run(
                [sys.executable, "tests/smoke.py", app.VERSION],
                env=dict(os.environ, DESK_PORT=str(server.server_port)),
                check=True,
            )
        finally:
            server.shutdown()
            thread.join()
