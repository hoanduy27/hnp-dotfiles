#!/usr/bin/env bash
# bspwm preselection on Hyprland's dwindle layout.
#   presel.sh dir  {west,south,north,east}   bspc node -p DIR      (same dir again cancels, like bspwm)
#   presel.sh ratio 0.N                      bspc node -o 0.N
#   presel.sh cancel                         bspc node -p cancel
#   presel.sh reapply                        (internal) re-arm the stored preselection
# The preselection belongs to the window that was focused when it was made;
# bspwmd.sh disarms it while another window is focused and applies the ratio
# to the next window inserted there.
source "$(dirname "$0")/bsp-lib.sh"

arm() { dispatch layoutmsg preselect "$1"; }
# presel.json is read by Quickshell (PreselFeedback.qml) to draw bspwm's presel feedback
publish() {
    jq -n --arg a "$(cat "$STATE/presel.addr")" --arg d "$(cat "$STATE/presel.dir")" \
          --argjson r "$(cat "$STATE/presel.ratio" 2>/dev/null || echo 0.52)" \
          '{address: $a, dir: $d, ratio: $r}' > "$STATE/presel.json.tmp"
    mv -f "$STATE/presel.json.tmp" "$STATE/presel.json"
}
disarm() { dispatch layoutmsg preselect x; }   # any other letter resets dwindle's override

case "$1" in
dir)
    case "$2" in west) d=l ;; south) d=d ;; north) d=u ;; east) d=r ;; *) exit 1 ;; esac
    addr=$(active_addr); [ -n "$addr" ] || exit 0
    if [ "$(cat "$STATE/presel.addr" 2>/dev/null)" = "$addr" ] && [ "$(cat "$STATE/presel.dir" 2>/dev/null)" = "$d" ]; then
        disarm; rm -f "$STATE"/presel.*; exit 0
    fi
    echo "$addr" > "$STATE/presel.addr"; echo "$d" > "$STATE/presel.dir"
    [ -f "$STATE/presel.ratio" ] || echo 0.52 > "$STATE/presel.ratio"     # bspwmrc split_ratio
    arm "$d"; publish
    ;;
ratio)
    addr=$(active_addr); [ -n "$addr" ] || exit 0
    echo "$2" > "$STATE/presel.ratio"
    if [ "$(cat "$STATE/presel.addr" 2>/dev/null)" != "$addr" ]; then
        # bspwm: setting a ratio on a node without preselection preselects its default direction
        echo "$addr" > "$STATE/presel.addr"
        w=$(active | jq '.size[0]'); h=$(active | jq '.size[1]')
        if [ "$w" -ge "$h" ]; then echo r; else echo d; fi > "$STATE/presel.dir"
        arm "$(cat "$STATE/presel.dir")"
    fi
    publish
    ;;
cancel)
    disarm; rm -f "$STATE"/presel.*
    ;;
reapply)
    [ -f "$STATE/presel.dir" ] && arm "$(cat "$STATE/presel.dir")"
    ;;
esac
