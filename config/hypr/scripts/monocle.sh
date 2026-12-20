#!/usr/bin/env bash
# bspc desktop -l next — toggle the focused desktop between tiled and monocle.
# Monocle = the focused window maximized over the others (borders kept);
# bspwmd.sh keeps whichever window gets focus (or opens) maximized.
# gapless_monocle: $HNP_GAPLESS_MONOCLE (hyprland.conf env, default true).
source "$(dirname "$0")/bsp-lib.sh"
ws=$(active_ws); f="$STATE/monocle"
# workspace rules need name:X for named desktops (negative ids)
sel=$(hyprctl -j activeworkspace | jq -r 'if .id < 0 then "name:" + .name else (.id | tostring) end')
touch "$f"
if grep -qxF -- "$ws" "$f"; then
    grep -vxF -- "$ws" "$f" > "$f.tmp"; mv -f "$f.tmp" "$f"
    hyprctl keyword workspace "$sel,gapsout:1" >/dev/null          # back to window_gap 1
    [ "$(active | jq '.fullscreen')" = 1 ] && dispatch fullscreenstate 0 -1
else
    echo "$ws" >> "$f"
    # gapless_monocle true: the maximized window fills the padded monitor, border kept;
    # false: it keeps the window_gap (1) around it
    [ "${HNP_GAPLESS_MONOCLE:-true}" = true ] && gaps=0 || gaps=1
    hyprctl keyword workspace "$sel,gapsout:$gaps" >/dev/null
    [ "$(active | jq '.floating')" = false ] && dispatch fullscreenstate 1 -1
fi
