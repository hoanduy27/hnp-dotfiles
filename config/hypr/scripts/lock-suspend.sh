#!/usr/bin/env bash
# ctrl+shift+Escape — was `betterlockscreen -s` (lock, then suspend).
# Suspend only once hyprlock is up (lock.sh may spend a moment preparing the media pill).
"$(dirname "$0")/lock.sh" &
for _ in $(seq 50); do pidof hyprlock >/dev/null && break; sleep 0.1; done
pidof hyprlock >/dev/null || exit 1   # never suspend unlocked
sleep 1                               # let the lock screen draw before the screen goes off
systemctl suspend
