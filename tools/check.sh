#!/usr/bin/env bash
# Runs every automatic check side by side. Usage: tools/check.sh [screenshot_dir]
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); make -s bridge || exit 1
(make -s test > "$T/core.log" 2>&1; echo $? > "$T/core.rc") &
(cd service && npm test > "$T/service.log" 2>&1; echo $? > "$T/service.rc") &
for p in life places; do
  (XDG_DATA_HOME="$T/$p" timeout 90 ./tools/godot/godot --headless --path game -- --autotest --part=$p > "$T/$p.log" 2>&1; echo $? > "$T/$p.rc") &
done
[ -n "$1" ] && (mkdir -p "$1"; XDG_DATA_HOME="$T/b" timeout 110 ./tools/godot/godot --path game -- --autotest "--shots=$1" > "$T/visual.log" 2>&1; echo $? > "$T/visual.rc") &
wait; bad=0
for l in "$T"/*.log; do n=$(basename "$l" .log); rc=$(cat "$T/$n.rc"); [ "$rc" = 0 ] || bad=1
  echo "[$n] exit $rc"; grep -aE "checks passed|AUTOTEST|FAIL|^FPS|SCRIPT ERROR|^. (pass|fail) |SHADER ERROR" "$l" | sort | uniq -c | head -15; grep -a -A3 "SCRIPT ERROR" "$l" | head -12; done
exit $bad
