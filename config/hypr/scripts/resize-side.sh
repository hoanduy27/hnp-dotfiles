#!/usr/bin/env bash
# resize-side.sh SIDE D    bspc node -z: move the focused window's SIDE (left|right|top|
# bottom) by D px, outward if D > 0, inward if D < 0; nothing at a screen edge.
# Hyprland can't pick the side: on a tiled window it moves the right / bottom edge if
# that one has a neighbour, else the left / top one, by the delta in screen direction
# (+ = right / down, whichever edge it is); with dwindle:smart_resizing it goes by where
# the pointer is, so that is off meanwhile. When it would move the other side, the
# neighbour across SIDE is resized instead: the edge between them is the same split.
# No state kept.
side="$1"; d="$2"
w=$(hyprctl -j activewindow); [ "$(jq -r '.address // empty' <<<"$w")" ] || exit 0
read -r addr fl x y ww hh ws mon < <(jq -r '"\(.address) \(.floating) \(.at[0]) \(.at[1]) \(.size[0]) \(.size[1]) \(.workspace.id) \(.monitor)"' <<<"$w")

if [ "$fl" = true ]; then      # floating: that edge moves, the opposite one stays
    case "$side" in
        left)   hyprctl --batch "dispatch resizewindowpixel $d 0,address:$addr; dispatch movewindowpixel $((-d)) 0,address:$addr" ;;
        right)  hyprctl dispatch resizewindowpixel "$d 0,address:$addr" ;;
        top)    hyprctl --batch "dispatch resizewindowpixel 0 $d,address:$addr; dispatch movewindowpixel 0 $((-d)),address:$addr" ;;
        bottom) hyprctl dispatch resizewindowpixel "0 $d,address:$addr" ;;
    esac >/dev/null
    exit 0
fi

# work area of the monitor, and how close counts as touching (gaps + border)
read -r ax ay aw ah < <(hyprctl -j monitors | jq -r --argjson m "$mon" '.[] | select(.id == $m)
    | "\(.x + .reserved[0]) \(.y + .reserved[1]) \(.width - .reserved[0] - .reserved[2]) \(.height - .reserved[1] - .reserved[3])"')
tol=$(( $(hyprctl -j getoption general:gaps_out | jq -r '.custom' | awk '{print $1+0}') + $(hyprctl -j getoption general:border_size | jq '.int') + 4 ))
at_left=$((   x - ax <= tol ));            at_right=$((  ax + aw - (x + ww) <= tol ))
at_top=$((    y - ay <= tol ));            at_bottom=$(( ay + ah - (y + hh) <= tol ))

case "$side" in
    # the edge moves by the delta in screen direction: outward is - for left / top
    left)   [ $at_left = 1 ] && exit 0;   own=$at_right;  dx=$((-d)); dy=0 ;;
    right)  [ $at_right = 1 ] && exit 0;  own=1;          dx=$d;      dy=0 ;;
    top)    [ $at_top = 1 ] && exit 0;    own=$at_bottom; dx=0;       dy=$((-d)) ;;
    bottom) [ $at_bottom = 1 ] && exit 0; own=1;          dx=0;       dy=$d ;;
    *) echo "usage: $0 left|right|top|bottom D" >&2; exit 1 ;;
esac
target=$addr
if [ "$own" = 0 ]; then
    # Hyprland would move our right / bottom edge: resize the neighbour across SIDE (its
    # right / bottom edge is the split we want to move, by the same screen delta)
    target=$(hyprctl -j clients | jq -r --arg a "$addr" --arg s "$side" --argjson ws "$ws" --argjson t 12 \
        --argjson x "$x" --argjson y "$y" --argjson w "$ww" --argjson h "$hh" '
        [ .[] | select(.workspace.id == $ws and .address != $a and .mapped and (.floating | not) and (.hidden | not))
          | . as $c | ($c.at[0] + $c.size[0]) as $cr | ($c.at[1] + $c.size[1]) as $cb
          | if $s == "left" then select(($x - $cr | fabs) <= $t)
                | {a: .address, o: ([$y + $h, $cb] | min) - ([$y, $c.at[1]] | max)}
            else select(($y - $cb | fabs) <= $t)
                | {a: .address, o: ([$x + $w, $cr] | min) - ([$x, $c.at[0]] | max)} end
          | select(.o > 0) ] | max_by(.o) | .a // empty')
    [ -n "$target" ] || exit 0
fi
hyprctl --batch "keyword dwindle:smart_resizing 0; dispatch resizewindowpixel $dx $dy,address:$target; keyword dwindle:smart_resizing $(hyprctl -j getoption dwindle:smart_resizing | jq .int)" >/dev/null
