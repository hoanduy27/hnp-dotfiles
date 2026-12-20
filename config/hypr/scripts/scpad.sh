#!/usr/bin/env bash
# super + r: the scratchpad terminal, as ~/.local/scripts/scpad did with xdo hide/show.
# The window lives on the normal desktops like any other (bspwm: sticky, floating,
# 1080x640 centred), so the windows under it stay usable and super + t tiles it among
# them. Hiding parks it, in whatever state it is (floating or tiled), on the never-shown
# special workspace "scpad"; showing brings it back onto the focused desktop.
# (A Hyprland special workspace can't be the scratchpad itself: while one is shown it
# takes all input on its monitor, and its windows tile only among themselves.)
source "$(dirname "$0")/bsp-lib.sh"

c=$(clients | jq -c 'first(.[] | select(.class == "scpad")) // empty')
[ -n "$c" ] || exec alacritty --class scpad

addr=$(jq -r '.address' <<<"$c")
if [ "$(jq -r '.workspace.name' <<<"$c")" = "special:scpad" ]; then
    ws=$(hyprctl -j monitors | jq -r 'first(.[] | select(.focused)) | .activeWorkspace
        | if .id < 0 then "name:" + .name else (.id | tostring) end')
    cmd="dispatch movetoworkspacesilent $ws,address:$addr; dispatch focuswindow address:$addr"
    # sticky again (Hyprland pins only floating windows)
    [ "$(jq '.floating' <<<"$c")" = true ] && cmd="$cmd; dispatch pin address:$addr"
else
    # a pinned window can't be moved to a special workspace: unpin it first
    cmd="dispatch movetoworkspacesilent special:scpad,address:$addr"
    [ "$(jq '.pinned' <<<"$c")" = true ] && cmd="dispatch pin address:$addr; $cmd"
fi
hyprctl --batch "$cmd" >/dev/null
