#!/usr/bin/env bash
# super + {_,shift + }{1-9,0}  ->  bspc {desktop -f,node -d} '^N'
# ^N = Nth desktop of `bspc query -D`: monitors in order, each monitor's desktops in
# creation order (desktops.sh keeps that list).
set -euo pipefail
d="$(dirname "$0")"
mode="$1"; n="$2"
mapfile -t list < <("$d/desktops.sh" list)
[ "$n" -ge 1 ] && [ "$n" -le "${#list[@]}" ] || exit 0     # bspwm: no such desktop -> nothing
t=${list[$((n - 1))]}
[[ $t =~ ^[0-9]+$ ]] || t="name:$t"
if [ "$mode" = focus ]; then
    "$d/desktops.sh" focus "${list[$((n - 1))]}"
else
    a=$(hyprctl -j activewindow | jq -r '.address // empty')
    [ -n "$a" ] && "$d/node.sh" to-desktop "$a" "$t"     # beside that desktop's focused window
fi
