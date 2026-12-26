#!/usr/bin/env bash
# desktop-nth.sh focus|move N   super + N / super + shift + N: the Nth desktop as the bar
# shows them: monitors left to right (stacked ones top to bottom); on each, numbered workspaces in order, named ones,
# then one empty slot numbered after all (same as quickshell/services/Desktops.qml).
# move sends the focused window there and stays (bspc node -d). show prints the target,
# list every desktop in that order ("SELECTOR MONITOR" lines). No state kept.
mode="$1"; n="$2"
order() {   # $1 = N (0: all)
  jq -rn --argjson ws "$(hyprctl -j workspaces)" --argjson mons "$(hyprctl -j monitors)" --argjson n "$1" '
    ($ws | map(select((.name | startswith("special:")) | not))) as $w
    | ([0] + [$w[] | select(.id > 0) | .id] | max + 1) as $next
    | [ foreach ($mons | sort_by(.x, .y))[] as $m ({next: $next, out: []};
          ($w | map(select(.monitor == $m.name))) as $mine
          | ($mine | map(select(.id > 0)) | sort_by(.id)) as $num
          | ($mine | map(select(.id <= 0)) | sort_by(.name)) as $named
          # an empty numbered one is the slot being visited: it stays last, where it was shown
          | .out = [ (($num | map(select(.windows > 0))) + $named + ($num | map(select(.windows == 0))))[] | {sel: (if .id > 0 then (.id | tostring) else "name:" + .name end), mon: $m.name} ]
          | if any($num[]; .windows == 0) then . else .out += [{sel: (.next | tostring), mon: $m.name}] | .next += 1 end;
          .out[]) ]
    | if $n == 0 then .[] else (.[$n - 1] // empty) end | "\(.sel) \(.mon)"'
}
[ "$mode" = list ] && { order 0; exit 0; }
read -r sel mon < <(order "$n")
[ -n "$sel" ] || exit 0       # no such desktop: nothing (as bspwm)
if [ "$mode" = show ]; then
    echo "$sel $mon"
elif [ "$mode" = move ]; then
    a=$(hyprctl -j activewindow | jq -r '.address // empty'); [ -n "$a" ] || exit 0
    exec "$(dirname "$0")/send-to.sh" "$a" "${sel#name:}" "$mon"
else
    exec "$(dirname "$0")/ws-go.sh" "${sel#name:}" "$mon"     # slides by the bar's order
fi
