#!/usr/bin/env bash
# ctrl+shift+Escape — was `betterlockscreen -s` (lock, then suspend).
pidof hyprlock >/dev/null || hyprlock &
sleep 1
systemctl suspend
