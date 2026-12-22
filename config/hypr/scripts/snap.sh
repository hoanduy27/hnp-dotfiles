#!/usr/bin/env bash
# Edge snap for floating windows (Windows / GNOME): drag a floating window to a screen
# edge and a preview (Quickshell SnapPreview.qml) shows where it goes; release to snap.
#   left / right edge      left / right half      top edge       maximize (work area)
#   corners                quarters                bottom edge    nothing
# A snapped window dragged away gets its size from before the snap back.
#   snap.sh start   mouse:272 or super pressed: watch for a floating window being dragged
#   snap.sh drop    mouse:272 released: snap (or restore) the dragged window
# Hyprland raises no event for a move, so the watcher polls while the button is down.
source "$(dirname "$0")/bsp-lib.sh"
J="$STATE/snap.json"          # current preview for Quickshell: {"monitor","x","y","w","h"}
RUN="$STATE/snap.run"         # watcher pid
STOP="$STATE/snap.stop"
SAVED="$STATE/snap.saved"     # addr w h: size before a snap
EDGE=8                        # px from the monitor edge that count as "at the edge"
CORNER=0.12                   # fraction of the edge, from a corner, that makes a quarter

case "${1:-}" in
drop) [ -f "$RUN" ] && : > "$STOP"; exit 0 ;;
start) ;;
*) exit 0 ;;
esac

# one watcher at a time
if [ -f "$RUN" ] && kill -0 "$(cat "$RUN")" 2>/dev/null; then exit 0; fi
echo $$ > "$RUN"; rm -f "$STOP" "$J"
MOVING="$STATE/snap.moving"   # a floating window is being dragged (desktops.sh waits with removals)
trap 'rm -f "$RUN" "$STOP" "$J" "$MOVING"; [ -f "$STATE/reconcile.pending" ] && "$(dirname "$0")/desktops.sh" reconcile' EXIT

gap=$(hyprctl -j getoption general:gaps_out | jq -r '.custom' | awk '{print $1+0}')
bs=$(hyprctl -j getoption general:border_size | jq '.int')
pad=$(( gap + bs ))

# zone under the pointer -> "x y w h" of the window (inside its border), or ""
zone() {   # $1 x $2 y, monitors json in $mons
    jq -r --argjson px "$1" --argjson py "$2" --argjson e "$EDGE" --argjson c "$CORNER" --argjson p "$pad" '
      . as $all
      # an edge shared with another monitor is for crossing over, not snapping (as on Windows)
      | def open(x; y): [ $all[] | select(x >= .x and x < .x + .width and y >= .y and y < .y + .height) ] | length == 0;
      .[] | select($px >= .x and $px < .x + .width and $py >= .y and $py < .y + .height)
      | (.x + .reserved[0]) as $wx | (.y + .reserved[1]) as $wy
      | (.width - .reserved[0] - .reserved[2]) as $ww | (.height - .reserved[1] - .reserved[3]) as $wh
      | (.x - 1) as $lx | (.x + .width) as $rx | (.y - 1) as $ty     # (jq args are lazy: bind first)
      | ($px - .x < $e and open($lx; $py)) as $L
      | (.x + .width - $px <= $e and open($rx; $py)) as $R
      | ($py - .y < $e and open($px; $ty)) as $T
      | ($py - .y < .height * $c) as $nt | (.y + .height - $py <= .height * $c) as $nb
      | ($px - .x < .width * $c) as $nl | (.x + .width - $px <= .width * $c) as $nr
      | (if   ($L and $nt) or ($T and $nl) then [0, 0, 0.5, 0.5]
         elif ($R and $nt) or ($T and $nr) then [0.5, 0, 0.5, 0.5]
         elif $L and $nb then [0, 0.5, 0.5, 0.5]
         elif $R and $nb then [0.5, 0.5, 0.5, 0.5]
         elif $L then [0, 0, 0.5, 1]
         elif $R then [0.5, 0, 0.5, 1]
         elif $T then [0, 0, 1, 1]
         else empty end) as $f
      | [ .name, ($wx + $ww * $f[0] + $p), ($wy + $wh * $f[1] + $p),
          ($ww * $f[2] - 2 * $p), ($wh * $f[3] - 2 * $p) ] | map(if type == "number" then floor else . end) | @tsv' <<<"$mons"
}

mons=$(hyprctl -j monitors)
t0=$(date +%s%3N); addr=""; last=""; slast=""; moving=0; cur=""
while :; do
    [ -f "$STOP" ] && break
    now=$(date +%s%3N)
    [ "$moving" = 0 ] && [ $((now - t0)) -gt 2500 ] && exit 0      # no drag started
    [ $((now - t0)) -gt 120000 ] && exit 0
    w=$(hyprctl -j activewindow)
    if [ "$(jq -r '.floating' <<<"$w")" = true ] && [ "$(jq -r '.fullscreen' <<<"$w")" = 0 ]; then
        a=$(jq -r '.address' <<<"$w"); pos=$(jq -r '"\(.at[0]) \(.at[1])"' <<<"$w"); sz=$(jq -r '"\(.size[0]) \(.size[1])"' <<<"$w")
        cpos=$(hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"')
        # a mouse drag moves the window with the pointer (super + arrows moves only the window);
        # its size stays: dragging the left / top border also moves it, but resizes it
        if [ "$moving" = 0 ] && [ "$a" = "$addr" ] && [ "$pos" != "$last" ] && [ "$sz" = "$slast" ]; then
            read -r x0 y0 <<<"$last"; read -r x1 y1 <<<"$pos"; read -r c0 d0 <<<"$clast"; read -r c1 d1 <<<"$cpos"
            dx=$(( (x1 - x0) - (c1 - c0) )); dy=$(( (y1 - y0) - (d1 - d0) ))
            [ ${dx#-} -le 3 ] && [ ${dy#-} -le 3 ] && { moving=1; : > "$MOVING"; }
        fi
        addr=$a; last=$pos; clast=$cpos; slast=$sz
    fi
    if [ "$moving" = 1 ]; then
        read -r cx cy < <(hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"')
        z=$(zone "$cx" "$cy")
        if [ "$z" != "$cur" ]; then
            cur=$z
            if [ -n "$z" ]; then
                read -r m x y ww hh <<<"$z"
                printf '{"monitor":"%s","x":%s,"y":%s,"w":%s,"h":%s}\n' "$m" "$x" "$y" "$ww" "$hh" > "$J.tmp" && mv -f "$J.tmp" "$J"
            else
                rm -f "$J"
            fi
        fi
    fi
    sleep 0.04
done

[ "$moving" = 1 ] && [ -n "$addr" ] || exit 0
sleep 0.05      # let Hyprland end its own move first
if [ -n "$cur" ]; then
    read -r _ x y ww hh <<<"$cur"
    # remember the size from before the first snap, to give it back when dragged off
    if ! grep -q "^$addr " "$SAVED" 2>/dev/null; then
        hyprctl -j clients | jq -r --arg a "$addr" '.[] | select(.address == $a) | "\(.address) \(.size[0]) \(.size[1])"' >> "$SAVED"
    fi
    hyprctl --batch "dispatch resizewindowpixel exact $ww $hh,address:$addr; dispatch movewindowpixel exact $x $y,address:$addr" >/dev/null
elif read -r _ sw sh < <(grep "^$addr " "$SAVED" 2>/dev/null); then
    # dragged off a snap: its old size back, still under the pointer
    sed -i "/^$addr /d" "$SAVED"
    read -r cx cy < <(hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"')
    hyprctl --batch "dispatch resizewindowpixel exact $sw $sh,address:$addr; dispatch movewindowpixel exact $((cx - sw / 2)) $((cy - 12)),address:$addr" >/dev/null
fi
