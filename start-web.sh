#!/usr/bin/env bash
# Play KS-1 in the browser. Usage: ./start-web.sh [port] [--no-open]
cd "$(dirname "$0")" || exit 1
PORT=8060; OPEN=1
for a in "$@"; do case $a in --no-open) OPEN=0;; *) PORT=$a;; esac; done
[ -s build/web/index.pck ] && [ -s build/web/ks1_core.wasm ] || tools/export_web.sh || exit 1
if [ $OPEN = 1 ]; then
  (for _ in $(seq 40); do curl -sfo /dev/null "http://localhost:$PORT/" && break; sleep .25; done
   for b in google-chrome google-chrome-stable chromium xdg-open; do command -v $b >/dev/null && exec $b "http://localhost:$PORT" >/dev/null 2>&1; done) &
fi
exec python3 tools/serve_web.py "$PORT"
