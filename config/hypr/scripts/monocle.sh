#!/usr/bin/env bash
# bspc desktop -l next — toggle the focused desktop between tiled and monocle.
# Monocle = the focused window maximized over the others (gapless, borders kept);
# bspwmd.sh keeps whichever window gets focus (or opens) maximized.
source "$(dirname "$0")/bsp-lib.sh"
ws=$(active_ws); f="$STATE/monocle"
touch "$f"
if grep -qx "$ws" "$f"; then
    grep -vx "$ws" "$f" > "$f.tmp"; mv -f "$f.tmp" "$f"
    [ "$(active | jq '.fullscreen')" = 1 ] && dispatch fullscreenstate 0 -1
else
    echo "$ws" >> "$f"
    [ "$(active | jq '.floating')" = false ] && dispatch fullscreenstate 1 -1
fi
