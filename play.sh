#!/usr/bin/env bash
# Starts KS-1. Also starts the AI service, and stops it when the game closes.
cd "$(dirname "$0")" || exit 1
[ -x tools/godot/godot ] && [ -d tools/godot-cpp/bin ] || ./setup.sh || exit 1
make -s bridge || exit 1
if [ -d service/node_modules ]; then
  node service/src/server.js > service/service.log 2>&1 & AI=$!
  trap 'kill $AI 2>/dev/null' EXIT
fi
./tools/godot/godot --path game "$@"
