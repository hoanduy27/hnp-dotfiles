#!/usr/bin/env bash
# Media on the lock screen (hyprlock.conf labels/image call this every second).
#   lock-media.sh title|artist          text for a label (Pango-escaped, empty when nothing plays)
#   lock-media.sh art                   path of the cover image (a transparent pixel when none)
#   lock-media.sh icon prev|toggle|next button glyph (empty when no player)
#   lock-media.sh prev|toggle|next      act on that player (the buttons' onclick)
# Same player as the bar's media pill: the first one playing, else the first one.
cache="$HOME/.cache/hnp/lock-art"
mkdir -p "$cache"

player=""
first=""
while read -r p; do
    [ -z "$p" ] && continue
    [ -z "$first" ] && first=$p
    if [ "$(playerctl -p "$p" status 2>/dev/null)" = Playing ]; then player=$p; break; fi
done < <(playerctl -l 2>/dev/null)
player=${player:-$first}

meta() { [ -n "$player" ] && playerctl -p "$player" metadata --format "$1" 2>/dev/null; }
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

case "$1" in
    title)  meta '{{title}}'  | sed -E 's/^(.{80}).+/\1…/' | esc ;;
    artist) meta '{{artist}}' | sed -E 's/^(.{80}).+/\1…/' | esc ;;
    icon)
        [ -z "$player" ] && exit
        case "$2" in
            prev) echo "󰒮" ;;
            next) echo "󰒭" ;;
            toggle) [ "$(meta '{{status}}')" = Playing ] && echo "󰏤" || echo "󰐊" ;;
        esac ;;
    prev)   [ -n "$player" ] && playerctl -p "$player" previous ;;
    next)   [ -n "$player" ] && playerctl -p "$player" next ;;
    toggle) [ -n "$player" ] && playerctl -p "$player" play-pause ;;
    art)
        blank="$cache/blank.png"
        [ -s "$blank" ] || base64 -d > "$blank" <<'PNG'
iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==
PNG
        url=$(meta '{{mpris:artUrl}}')
        case "$url" in
            file://*)
                path=$(python3 -Ic 'import sys,urllib.parse as u; print(u.unquote(sys.argv[1][7:]))' "$url")
                [ -f "$path" ] && { echo "$path"; exit; } ;;
            http://*|https://*)
                f="$cache/$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
                [ -s "$f" ] || curl -fsL --max-time 3 -o "$f" "$url" || rm -f "$f"
                [ -s "$f" ] && { echo "$f"; exit; } ;;
        esac
        echo "$blank" ;;
esac
