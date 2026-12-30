#!/usr/bin/env python3
"""Serve build/web on this computer only. Usage: serve_web.py [port]"""
import http.server, os, sys
port = int(sys.argv[1]) if len(sys.argv) > 1 else 8060
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "web")
class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm", ".js": "text/javascript", ".pck": "application/octet-stream"}
    def __init__(self, *a, **k): super().__init__(*a, directory=root, **k)
    def end_headers(self): self.send_header("Cache-Control", "no-cache"); super().end_headers()   # A new export shows up on reload.
    def log_message(self, fmt, *a):
        if len(a) > 1 and str(a[1]).startswith(("4", "5")): super().log_message(fmt, *a)
try: server = http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler)
except OSError as e: sys.exit(f"Port {port} is not free ({e.strerror}). Try: ./start-web.sh {port + 1}")
print(f"KS-1 is running at http://localhost:{port}  (Ctrl+C stops it)", flush=True)
try: server.serve_forever()
except KeyboardInterrupt: print()
