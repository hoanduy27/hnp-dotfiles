#!/usr/bin/env bash
# Lock with a random wallpaper from the desktop wallpaper folder (same folder as
# the Quickshell wallpaper layer). hyprlock.conf reads the picked file through a
# fixed symlink. hyprlock cannot decode AVIF/BMP, so only JPEG, PNG and WebP are used.
pidof hyprlock >/dev/null && exit 0
link="$HOME/.cache/hnp/lock-wallpaper"
mkdir -p "${link%/*}"
pick=$(find "$HOME/Pictures/Wallpapers" -maxdepth 1 -type f \
         \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | shuf -n 1)
if [ -n "$pick" ]; then ln -sfn "$pick" "$link"; else rm -f "$link"; fi
"${0%/*}/lock-media.sh" art >/dev/null   # creates the blank cover hyprlock.conf starts with
exec hyprlock "$@"
