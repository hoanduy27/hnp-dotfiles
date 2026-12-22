#!/usr/bin/env bash
# Shared helpers for the window scripts (sourced, not run): snap.sh, scpad.sh.
STATE="${XDG_RUNTIME_DIR:-/tmp}/hnp-bspwm"
mkdir -p "$STATE"

active()      { hyprctl -j activewindow; }
active_addr() { active | jq -r '.address // empty'; }
active_ws()   { hyprctl -j activeworkspace | jq '.id'; }
clients()     { hyprctl -j clients; }
# tiled, mapped windows of a workspace
ws_tiled()    { clients | jq --argjson w "$1" '[ .[] | select(.workspace.id == $w and .mapped and (.floating | not) and (.hidden | not)) ]'; }
# has_tag ADDR TAG  (tags set by `tagwindow` carry a trailing "*")
has_tag() {
    clients | jq -e --arg a "$1" --arg t "$2" \
        'any(.[] | select(.address == $a) | .tags[]?; sub("\\*$"; "") == $t)' >/dev/null
}
dispatch() { hyprctl dispatch "$@" >/dev/null; }
