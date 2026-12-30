#!/usr/bin/env bash
# One-time setup on a new computer (Linux x86_64). Needs g++, make, git, curl, unzip, python3, node 20+.
set -e
cd "$(dirname "$0")"
mkdir -p tools/godot
if [ ! -x tools/godot/godot ]; then
  curl -L -o tools/godot/g.zip https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
  unzip -qo tools/godot/g.zip -d tools/godot && rm tools/godot/g.zip && mv tools/godot/Godot_v4.8* tools/godot/godot && chmod +x tools/godot/godot
fi
[ -d tools/godot-cpp ] || git clone --depth 1 -b godot-4.5-stable https://github.com/godotengine/godot-cpp tools/godot-cpp
if [ ! -f tools/godot-cpp/bin/libgodot-cpp.linux.template_debug.x86_64.a ]; then
  python3 -m pip install -q --target tools/pylib scons
  (cd tools/godot-cpp && PYTHONPATH=../pylib python3 -m SCons -j4 platform=linux target=template_debug build_profile=../../bridge/build_profile.json)
fi
(cd service && npm install --no-fund --no-audit)
make bridge
./tools/godot/godot --headless --path game --import
echo "Ready. Run ./play.sh"
