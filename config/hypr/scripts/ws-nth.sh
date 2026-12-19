#!/usr/bin/env bash
# super + {_,shift + }{1-9,0}  ->  bspc {desktop -f,node -d} '^N'
# ^N is the Nth desktop in bspwm order: monitors in order (laptop panel
# first), each monitor's desktops as the bar shows them, including the one
# empty trailing desktop kept by dynamic-desktops.sh.
set -euo pipefail
mode="$1"; n="$2"

mons=$(hyprctl -j monitors | jq -c 'sort_by(.id) | .[] | {id, name}')
ws=$(hyprctl -j workspaces)
maxid=$(jq '[ .[] | select(.id > 0) | .id ] | max // 0' <<<"$ws")

list=()   # entries: "ID" or "NEW:<monitor>"
while read -r m; do
    mid=$(jq '.id' <<<"$m"); mname=$(jq -r '.name' <<<"$m")
    mapfile -t ids < <(jq -r --argjson m "$mid" '
        [ .[] | select(.monitorID == $m and (.name | startswith("special:") | not)) ]
        | sort_by([(.id < 0), (if .id < 0 then -.id else .id end)]) | .[] | (if .id < 0 then "name:" + .name else (.id | tostring) end)' <<<"$ws")
    list+=("${ids[@]}")
    empty=$(jq --argjson m "$mid" '[ .[] | select(.monitorID == $m and .windows == 0 and .id > 0) ] | length' <<<"$ws")
    [ "$empty" -eq 0 ] && list+=("NEW:$mname")
done <<<"$mons"

[ "$n" -ge 1 ] && [ "$n" -le "${#list[@]}" ] || exit 0     # bspwm: no such desktop -> nothing
t=${list[$((n - 1))]}
if [[ $t == NEW:* ]]; then
    mon=${t#NEW:}; t=$((maxid + 1))
    hyprctl keyword workspace "$t,monitor:$mon" >/dev/null
fi
if [ "$mode" = focus ]; then
    hyprctl dispatch workspace "$t" >/dev/null
else
    hyprctl dispatch movetoworkspacesilent "$t" >/dev/null
fi
