#!/usr/bin/env bash
# Focus the previous/next desktop on the focused monitor — Hyprland port of
# `bspc desktop -f {prev,next}.local` combined with dynamic-desktops.sh.
#
# bspwm kept exactly one empty trailing desktop per monitor, so cycling past
# the last occupied desktop landed on an empty one, and cycling again wrapped
# to the first. Hyprland deletes empty workspaces as soon as they lose focus,
# so the trailing empty desktop is "virtual": it is created on demand with
# the next free id (like dynamic-desktops.sh's next_name).
set -euo pipefail
dir="${1:-next}"

mon=$(hyprctl -j activeworkspace | jq '.monitorID')
cur=$(hyprctl -j activeworkspace | jq -r 'if .id < 0 then "name:" + .name else (.id | tostring) end')
ws=$(hyprctl -j workspaces)

# Desktops on this monitor, in bar order: numbered ones ascending, then named
# ones (Hyprland gives named workspaces negative ids); special ones excluded.
mapfile -t ids < <(jq -r --argjson m "$mon" '
    [ .[] | select(.monitorID == $m and (.name | startswith("special:") | not)) ]
    | sort_by([(.id < 0), (if .id < 0 then -.id else .id end)])
    | .[] | (if .id < 0 then "name:" + .name else (.id | tostring) end)' <<<"$ws")

# Is there already an empty, non-pinned desktop in the list?
has_empty=$(jq -r --argjson m "$mon" '
    [ .[] | select(.monitorID == $m and .windows == 0 and .id > 0) ] | length' <<<"$ws")

seq=("${ids[@]}")
[ "$has_empty" -eq 0 ] && seq+=("NEW")

n=${#seq[@]}
idx=0
for i in "${!seq[@]}"; do [ "${seq[$i]}" = "$cur" ] && idx=$i; done

if [ "$dir" = "prev" ]; then idx=$(( (idx - 1 + n) % n )); else idx=$(( (idx + 1) % n )); fi
target=${seq[$idx]}

if [ "$target" = "NEW" ]; then
    max=$(jq '[ .[] | select(.id > 0) | .id ] | max // 0' <<<"$ws")
    hyprctl dispatch workspace $(( max + 1 )) >/dev/null
else
    hyprctl dispatch workspace "$target" >/dev/null
fi
