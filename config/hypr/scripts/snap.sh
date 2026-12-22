#!/usr/bin/env bash
# Edge snap for floating windows (Windows / GNOME): drag a floating window to a screen
# edge, a preview shows where it goes, release to snap. The watcher is snap.py.
#   snap.sh start   mouse:272 or super pressed: watch for a floating window being dragged
#   snap.sh drop    mouse:272 released: snap (or restore) the dragged window
STATE="${XDG_RUNTIME_DIR:-/tmp}/hnp-bspwm"
case "${1:-}" in
    start) exec python3 "$(dirname "$0")/snap.py" ;;
    drop)  [ -f "$STATE/snap.run" ] && : > "$STATE/snap.stop" ;;
esac
exit 0
