#!/usr/bin/env bash
# send-to.sh ADDR DESKTOP [MONITOR] [follow]
# Move a window to a desktop (workspace number or name). A desktop Hyprland has not made
# yet is made on MONITOR (Hyprland would use the focused one). follow = focus the window
# there afterwards (its desktop shows). Used by the overview's drag and drop.
addr="$1"; name="$2"; mon="${3:-}"; follow="${4:-}"
[[ $name =~ ^[0-9]+$ ]] && sel="$name" || sel="name:$name"
exists=$(hyprctl -j workspaces | jq --arg n "$name" 'any(.[]; .name == $n)')
cmd="dispatch movetoworkspacesilent $sel,address:$addr"
[ "$exists" = false ] && [ -n "$mon" ] && cmd="$cmd; dispatch moveworkspacetomonitor $sel $mon"
[ "$follow" = follow ] && cmd="$cmd; dispatch focuswindow address:$addr"
hyprctl --batch "$cmd" >/dev/null
