#!/usr/bin/env bash
# Tap super = toggle the Quickshell window overview (GNOME/Ubuntu style).
#   overview-tap.sh down   super pressed       (bindn ... Super_L)
#   overview-tap.sh used   super used for something Hyprland may not notice (super + scroll)
#   overview-tap.sh up     super released      (bindr SUPER, Super_L)
# Hyprland already skips the release bind after super + another key, but not reliably
# after super + scroll/drag, so a tap must also be short and without a scroll in between.
st="${XDG_RUNTIME_DIR:-/tmp}/hnp-overview-tap"
now=$(date +%s%3N)
case "$1" in
    down) echo "$now" > "$st" ;;
    used) echo 0 > "$st" ;;
    up)
        t=$(cat "$st" 2>/dev/null || echo 0)
        echo 0 > "$st"
        [ "$t" -gt 0 ] && [ $((now - t)) -lt 500 ] && exec qs ipc call overview toggle ;;
esac
exit 0
