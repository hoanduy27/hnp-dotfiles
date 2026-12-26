#!/usr/bin/env bash
# Wayland port of the sxhkd screenshot bindings.
#   full   (Print)            save ~/screenshots/screenshot_%Y%m%d_%H%M%S.png
#                             and copy it to the clipboard   (was scrot + xclip)
#   region (Shift+Print, F6)  select a region, copy to clipboard
#                                                            (was maim + slop + xclip)
# region freezes the screen first, as Windows' snipping tool does: slurp takes the keyboard,
# and the shell's popups (media card, wifi / bluetooth / sound cards) close when anything
# else takes focus, so they were gone before the selection. Now every screen is captured
# at once, the selection is cut from that capture, and while selecting hyprpicker (if
# installed) shows it frozen on screen.
set -euo pipefail
case "${1:-full}" in
    full)
        mkdir -p ~/screenshots
        f=~/screenshots/screenshot_$(date +%Y%m%d_%H%M%S).png
        grim "$f"
        wl-copy --type image/png < "$f"
        ;;
    region)
        tmp=$(mktemp --suffix .png)
        freeze=""
        trap 'rm -f "$tmp"; [ -n "$freeze" ] && kill "$freeze" 2>/dev/null; true' EXIT
        # the whole layout as it is now: grim's canvas starts at the layout's top-left and
        # is drawn at the highest output scale (its default)
        grim "$tmp"
        read -r x0 y0 scale < <(hyprctl -j monitors | jq -r '[.[] | select(.disabled | not)]
            | "\(map(.x) | min) \(map(.y) | min) \(map(.scale) | max)"')
        if command -v hyprpicker >/dev/null; then
            hyprpicker -r -z >/dev/null 2>&1 & freeze=$!
            sleep 0.2                                  # its frozen frame is up
        fi
        geom=$(slurp) || exit 0                        # "X,Y WxH", logical layout coordinates
        [ -n "$freeze" ] && { kill "$freeze" 2>/dev/null; freeze=""; }
        read -r x y w h < <(tr ',x' '  ' <<<"$geom")
        crop=$(awk -v x="$x" -v y="$y" -v w="$w" -v h="$h" -v x0="$x0" -v y0="$y0" -v s="$scale" \
            'BEGIN { printf "%dx%d+%d+%d", w*s + 0.5, h*s + 0.5, (x-x0)*s + 0.5, (y-y0)*s + 0.5 }')
        magick "$tmp" -crop "$crop" +repage png:- | wl-copy --type image/png
        ;;
esac
