#!/bin/sh

NC='%{F-}'
NC_BGM='%{B-}'
ARTIST_FG='%{F#1f1f1f}'
ARTIST_BG='%{B#cfd8ff}'
SONG_FG='%{F#1f1f1f}'
SONG_BG='%{B#1a2e1a}'

# Raise the window/tab of the app currently playing media.
focus_player() {
    player=$(playerctl -l 2> /dev/null | tail -n1)
    [ -z "$player" ] && exit 0

    # MPRIS's own Raise method is preferred: browsers like Firefox/Zen
    # implement it to switch to the exact playing tab, not just the
    # window, which a wmctrl/xdotool title match can't do.
    if busctl --user call "org.mpris.MediaPlayer2.$player" /org/mpris/MediaPlayer2 \
        org.mpris.MediaPlayer2 Raise 2> /dev/null; then
        # echo 1
        exit 0
    fi

    # Hyprland: focus a window whose class matches the player (Firefox-family
    # MPRIS extensions all report "firefox"), else one whose title has the track.
    base=${player%%.*}
    title=$(playerctl metadata title 2> /dev/null)
    addr=$(hyprctl -j clients | jq -r --arg b "$base" --arg t "$title" '
        ( [ .[] | select(.class | test($b; "i")) ]
        + (if $b == "firefox" then [ .[] | select(.class | test("firefox|zen|librewolf|waterfox|floorp"; "i")) ] else [] end)
        + (if $t != "" then [ .[] | select(.title | contains($t)) ] else [] end)
        ) | first | .address // empty')
    [ -n "$addr" ] && hyprctl dispatch focuswindow "address:$addr" > /dev/null
    exit 0
}

[ "$1" = "--focus" ] && focus_player

player_status=$(playerctl status 2> /dev/null)
artist=$(playerctl metadata artist)
title=$(playerctl metadata title)

if [ "$player_status" = "Playing" ]; then
    echo "${ARTIST_BG}${ARTIST_FG}  ${artist} ${NC}${NC_BGM} ${SONG_BG} ${title}"
elif [ "$player_status" = "Paused" ]; then
    echo "${ARTIST_BG}${ARTIST_FG} 󰽺 ${artist} ${NC}${NC_BGM} ${SONG_BG} ${title}"
elif [ -n "$artist" ] || [ -n "$title" ]; then
    if [ -z "$artist" ]; then
        artist="[Unknown]"
    fi
    if [ -z "$title" ]; then
        title="[ひみつ！]"
    fi
    echo "${ARTIST_BG}${ARTIST_FG}  ${artist} ${NC}${NC_BGM} ${SONG_BG} ${title}"
else
    echo  "Iterate!"
fi