#!/usr/bin/env bash
# Media pill on the lock screen (OneUI-like); hyprlock.conf polls this every second.
#   lock-media.sh card                  pill background image (a transparent pixel when no player)
#   lock-media.sh art                   cover, cropped square for the round frame (transparent when none)
#   lock-media.sh title|artist          label text (Pango-escaped, empty when no player)
#   lock-media.sh progress              "1:02 ━━━━●──── 3:45" (empty when the length is unknown)
#   lock-media.sh icon prev|toggle|next button glyph (empty when no player)
#   lock-media.sh prev|toggle|next      act on that player (the buttons' onclick)
# Same player as the bar's media pill: the first one playing, else the first one.
cache="$HOME/.cache/hnp/lock-art"
mkdir -p "$cache"
blank="$cache/blank.png"
card="$cache/card-38x13.png"   # size in the name: changing it makes a new one

# solid RGBA PNG: png <file> <w> <h> <r> <g> <b> <a>
png() {
    python3 -I - "$@" <<'PY'
import sys, struct, zlib
f, w, h, *rgba = sys.argv[1], *map(int, sys.argv[2:])
row = b"\0" + bytes(rgba) * w
chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
open(f, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(row * h)) + chunk(b"IEND", b""))
PY
}
[ -s "$blank" ] || png "$blank" 1 1 0 0 0 0
# 38x13 -> drawn at 380x130 by hyprlock (image size = shorter side); colour = pill glass
[ -s "$card" ] || png "$card" 38 13 16 18 22 170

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
cut_to() { sed -E "s/^(.{$1}).+/\1…/"; }

case "$1" in
    card)   [ -n "$player" ] && echo "$card" || echo "$blank" ;;
    title)  t=$(meta '{{title}}' | cut_to 26 | esc); [ -n "$t" ] && echo "<b>$t</b>" ;;
    artist) meta '{{artist}}' | cut_to 32 | esc ;;
    progress)
        len=$(meta '{{mpris:length}}')
        [ -n "$len" ] && [ "$len" -gt 0 ] 2>/dev/null || exit
        pos=$(playerctl -p "$player" position 2>/dev/null) || exit
        python3 -I - "$pos" "$len" <<'PY'
import sys
pos, length = float(sys.argv[1]), int(sys.argv[2]) / 1e6
n = 18
k = min(n, max(0, round(n * pos / length)))
t = lambda s: f"{int(s) // 60}:{int(s) % 60:02d}"
print(f"{t(pos)}  " + "━" * k + "●" + "─" * (n - k) + f"  {t(length)}")
PY
        ;;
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
        url=$(meta '{{mpris:artUrl}}')
        src=""
        case "$url" in
            file://*)
                src=$(python3 -Ic 'import sys,urllib.parse as u; print(u.unquote(sys.argv[1][7:]))' "$url")
                [ -f "$src" ] || src="" ;;
            http://*|https://*)
                src="$cache/dl-$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
                [ -s "$src" ] || curl -fsL --max-time 3 -o "$src" "$url" || { rm -f "$src"; src=""; } ;;
        esac
        [ -z "$src" ] && { echo "$blank"; exit; }
        # centre-crop to a square so rounding = -1 draws a circle, not a stadium
        sq="$cache/sq-$(printf '%s' "$src$(stat -c %Y "$src")" | md5sum | cut -d' ' -f1).png"
        if [ ! -s "$sq" ] && command -v magick >/dev/null; then
            magick "$src" -resize 192x192^ -gravity center -extent 192x192 "$sq" 2>/dev/null || rm -f "$sq"
            find "$cache" -name 'sq-*' -mmin +1440 -delete; find "$cache" -name 'dl-*' -mmin +1440 -delete
        fi
        [ -s "$sq" ] && echo "$sq" || echo "$src" ;;
esac
