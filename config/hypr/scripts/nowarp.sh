#!/usr/bin/env bash
# nowarp.sh CMD...  run CMD with Hyprland's cursor warps off (focusing a window or
# monitor moves the pointer onto it otherwise), then put the setting back.
# Used after an overview drag: the pointer stays where you dropped the window.
# Nested / concurrent runs: a counter, only the last one out restores.
d="${XDG_RUNTIME_DIR:-/tmp}/hnp-nowarp"; mkdir -p "$d"
exec 9>"$d/lock"
flock 9
n=$(cat "$d/count" 2>/dev/null || echo 0)
if [ "$n" -le 0 ]; then
    hyprctl getoption cursor:no_warps -j | jq -r '.int' > "$d/saved"
    hyprctl keyword cursor:no_warps 1 >/dev/null
fi
echo $((n + 1)) > "$d/count"
flock -u 9
"$@"; rc=$?
flock 9
n=$(( $(cat "$d/count") - 1 )); echo "$n" > "$d/count"
[ "$n" -gt 0 ] || hyprctl keyword cursor:no_warps "$(cat "$d/saved" 2>/dev/null || echo 0)" >/dev/null
exit $rc
