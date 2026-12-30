#!/usr/bin/env bash
# Runs every automatic check side by side. Usage: tools/check.sh [screenshot_dir [life|places|drive|cafe|district|street|brawl]]
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); make -s import || exit 1
# game NAME SECONDS ARGS...: one playthrough. A script that does not parse would hang until the limit, so stop at once.
game() {
  local n=$1 limit=$2; shift 2
  XDG_DATA_HOME="$T/data-$n" timeout "$limit" ./tools/godot/godot "$@" > "$T/$n.log" 2>&1 & local pid=$!
  while kill -0 $pid 2>/dev/null; do grep -aq "Parse Error" "$T/$n.log" && kill $pid; sleep .5; done
  wait $pid; echo $? > "$T/$n.rc"
}
(make -s test > "$T/core.log" 2>&1; echo $? > "$T/core.rc") &
(cd service && npm test > "$T/service.log" 2>&1; echo $? > "$T/service.rc") &
for p in life places drive cafe district street brawl; do
  game $p 90 --headless --path game -- --autotest --part=$p &
done
[ -n "$1" ] && mkdir -p "$1" && game visual 110 --path game -- --autotest "--shots=$1" ${2:+--part=$2} &
wait; bad=0
for l in "$T"/*.log; do n=$(basename "$l" .log); rc=$(cat "$T/$n.rc"); if grep -aqE "SCRIPT ERROR|SHADER ERROR" "$l"; then rc="$rc, but with script errors"; fi; [ "$rc" = 0 ] || bad=1
  echo "[$n] exit $rc"; grep -aE "checks passed|AUTOTEST|FAIL|^FPS|SCRIPT ERROR|^. (pass|fail) |SHADER ERROR" "$l" | sort | uniq -c | head -15; grep -a -A3 "SCRIPT ERROR" "$l" | head -12; done
exit $bad
