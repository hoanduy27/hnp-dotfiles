#!/usr/bin/env bash
# ctrl+shift+Escape — was `betterlockscreen -s` (lock, then suspend).
"$(dirname "$0")/lock.sh" &
sleep 1
systemctl suspend
