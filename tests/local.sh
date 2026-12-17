#!/bin/bash
set -eu
python3 -m unittest discover -s tests -p unit.py
export PYTHONPATH=. VERSION=local
python3 - <<'PY'
import os, subprocess, sys, tempfile, threading
with tempfile.TemporaryDirectory() as tmp:
    os.environ["DB"] = tmp + "/desk.db"
    import app
    app.init()
    with app.ThreadingHTTPServer(("127.0.0.1", 0), app.Handler) as server:
        port = str(server.server_port)
        print("Local test port", port, flush=True)
        os.environ["DESK_PORT"] = port
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            with open("local.log", "w") as log:
                sys.stdout = log
                subprocess.run([sys.executable, "tests/smoke.py", "local"], check=True)
                subprocess.run(["k6", "run", "-q", "-e", "DESK_PORT="+port, "--summary-export=local-summary.json", "tests/load.js"], check=True)
        finally:
            sys.stdout = sys.__stdout__
            server.shutdown()
PY
