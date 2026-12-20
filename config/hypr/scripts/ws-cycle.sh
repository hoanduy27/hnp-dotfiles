#!/usr/bin/env bash
# bspc desktop -f {prev,next}.local: previous/next desktop of the focused monitor,
# in creation order (desktops.sh), wrapping around like bspwm's cyclic selectors.
set -euo pipefail
d="$(dirname "$0")"
dir="${1:-next}"
"$d/overview-tap.sh" used    # super + scroll is not a super tap
read -r mon cur < <(hyprctl -j activeworkspace | jq -r '"\(.monitor) \(.name)"')
mapfile -t list < <("$d/desktops.sh" list "$mon")
n=${#list[@]}; [ "$n" -gt 0 ] || exit 0
idx=0
for i in "${!list[@]}"; do [ "${list[$i]}" = "$cur" ] && idx=$i; done
if [ "$dir" = prev ]; then idx=$(( (idx - 1 + n) % n )); else idx=$(( (idx + 1) % n )); fi
t=${list[$idx]}
[[ $t =~ ^[0-9]+$ ]] || t="name:$t"
"$d/desktops.sh" focus "${list[$idx]}"
