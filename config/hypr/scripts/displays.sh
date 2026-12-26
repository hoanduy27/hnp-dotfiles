#!/usr/bin/env bash
# displays.sh — arrange the screens (settings menu → Displays).
# Opens nwg-displays. Its Apply writes ~/.config/hypr/monitors.conf, which hyprland.conf
# sources, so the layout changes at once (Keep / Revert in its own dialog). Once the
# window is closed, if monitors.conf changed, the layout on screen is saved as kanshi's
# profile for exactly these displays (display-save.py): plugging the same set in again
# restores it, as Windows does.
d="$(dirname "$0")"
f="$HOME/.config/hypr/monitors.conf"
pgrep -f '/nwg-displays' >/dev/null && exit 0
before=$(stat -c %Y "$f" 2>/dev/null)
nwg-displays
[ "$(stat -c %Y "$f" 2>/dev/null)" = "$before" ] && exit 0
sleep 1                                   # Hyprland reloads monitors.conf
msg=$(python3 "$d/display-save.py" | head -1)
notify-send -a Displays "Display layout saved" "${msg:-saved}"
