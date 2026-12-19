#!/usr/bin/env bash
# dock-pin.sh pin|unpin DESKTOP_ID — plank's "Keep in Dock" on plank's own files,
# so the X11 session's plank sees the same launchers.
set -euo pipefail
dir=~/.config/plank/dock1/launchers
key=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
mode=$1; id=$2; item="$id.dockitem"
mkdir -p "$dir"
items=$(gsettings get "$key" dock-items 2>/dev/null | tr -d "[]' " | tr , '\n' | grep -v '^$' || true)
[ -n "$items" ] || items=$(ls "$dir")
if [ "$mode" = pin ]; then
    file=""
    for d in ~/.local/share/applications /usr/local/share/applications /usr/share/applications /var/lib/flatpak/exports/share/applications; do
        [ -f "$d/$id.desktop" ] && { file="$d/$id.desktop"; break; }
    done
    [ -n "$file" ] || exit 1
    printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$file" > "$dir/$item"
    grep -qx "$item" <<<"$items" || items=$(printf '%s\n%s' "$items" "$item")
else
    rm -f "$dir/$item"
    items=$(grep -vx "$item" <<<"$items" || true)
fi
list=$(grep -v '^$' <<<"$items" | sed "s/.*/'&'/" | paste -sd, -)
gsettings set "$key" dock-items "[$list]" 2>/dev/null || true
