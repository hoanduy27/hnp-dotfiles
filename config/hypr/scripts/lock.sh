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
# hyprlock draws an image's `path` at once but runs its reload_cmd only after reload_time,
# so point the media pill's starting images at the right files now (else 1 s of blank box)
media="${0%/*}/lock-media.sh"
ln -sfn "$("$media" card)" "$HOME/.cache/hnp/lock-art/now-card"
ln -sfn "$("$media" art)"  "$HOME/.cache/hnp/lock-art/now-art"
exec hyprlock "$@"
