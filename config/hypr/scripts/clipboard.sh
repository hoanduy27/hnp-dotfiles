#!/usr/bin/env bash
# super+v — clipboard history picker. Wayland port of ~/.local/scripts/clipboard.sh:
# history is recorded by `wl-paste --watch cliphist store` (hyprland.conf,
# 50 items), shown newest-first in rofi; picking an entry copies it to the
# clipboard and primary selection and moves it back to the top.
set -euo pipefail
case "${1:-show}" in
    show)
        if [ -z "$(cliphist list | head -1)" ]; then
            rofi -e "No clipboard history yet"; exit 0
        fi
        sel=$(cliphist list | rofi -dmenu -i -p "Clipboard" -no-custom -display-columns 2) || exit 0
        text=$(cliphist decode <<<"$sel")
        printf '%s' "$text" | wl-copy
        printf '%s' "$text" | wl-copy --primary
        ;;
    clear)
        cliphist wipe
        rofi -e "Clipboard history cleared"
        ;;
    *)
        echo "Usage: $0 {show|clear}"; exit 1 ;;
esac
