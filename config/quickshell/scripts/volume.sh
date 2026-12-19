#!/usr/bin/env bash
# Prints "<percent> <dB> <muted>" for the default sink now and on every change.
show() {
    local v m
    v=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | head -1)
    m=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')
    pct=$(grep -oE '[0-9]+%' <<<"$v" | head -1 | tr -d %)
    db=$(grep -oE '(-?[0-9]+\.[0-9]+|-inf) dB' <<<"$v" | head -1 | cut -d' ' -f1)
    echo "${pct:-0} ${db:--inf} ${m:-no}"
}
show
pactl subscribe 2>/dev/null | grep --line-buffered -E "on (sink|server) " | while read -r _; do show; done
