#!/usr/bin/env bash
# Wayland port of the sxhkd screenshot bindings.
#   full   (Print)            save ~/screenshots/screenshot_%Y%m%d_%H%M%S.png
#                             and copy it to the clipboard   (was scrot + xclip)
#   region (Shift+Print, F6)  select a region, copy to clipboard
#                                                            (was maim + slop + xclip)
set -euo pipefail
case "${1:-full}" in
    full)
        mkdir -p ~/screenshots
        f=~/screenshots/screenshot_$(date +%Y%m%d_%H%M%S).png
        grim "$f"
        wl-copy --type image/png < "$f"
        ;;
    region)
        geom=$(slurp) || exit 0
        grim -g "$geom" - | wl-copy --type image/png
        ;;
esac
