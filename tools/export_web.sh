#!/usr/bin/env bash
# Builds the browser version into build/web. The first run downloads the compiler and export templates.
set -e -o pipefail
cd "$(dirname "$0")/.."
mkdir -p core/build build/web
EM=6.0.12   # The version Godot 4.8's own Web templates are built with.
python3 tools/get_web_templates.py
if [ ! -x tools/emsdk/upstream/emscripten/emcc ]; then
  [ -d tools/emsdk ] || git clone -q --depth 1 https://github.com/emscripten-core/emsdk tools/emsdk
  # emsdk's last step fails on the ";" in this folder's name, after everything is unpacked. So write its config here instead.
  (cd tools/emsdk && ./emsdk install $EM) || [ -x tools/emsdk/upstream/bin/clang ]
fi
if [ ! -f tools/emsdk/.emscripten ]; then
  python3 - "$PWD/tools/emsdk" > core/build/emscripten.cfg <<'PY'
import glob, sys
r = sys.argv[1]
print(f"LLVM_ROOT = {r + '/upstream/bin'!r}\nBINARYEN_ROOT = {r + '/upstream'!r}\nNODE_JS = {glob.glob(r + '/node/*/bin/node')[0]!r}")
PY
  mv core/build/emscripten.cfg tools/emsdk/.emscripten
fi
make -s -j4 import web-core
./tools/godot/godot --headless --path game --export-release Web ../build/web/index.html 2>&1 | tee build/export.log
if grep -E "SCRIPT ERROR|Parse Error|Project export .*failed|^ERROR: .*(export|template)" build/export.log; then echo "Export failed."; exit 1; fi
cp core/build/web/ks1_core.js core/build/web/ks1_core.wasm web/ks1_glue.js build/web/
for f in index.html index.js index.wasm index.pck ks1_core.js ks1_core.wasm ks1_glue.js; do [ -s build/web/$f ] || { echo "Missing build/web/$f"; exit 1; }; done
echo "Web version ready in build/web ($(du -sh build/web | cut -f1))."
