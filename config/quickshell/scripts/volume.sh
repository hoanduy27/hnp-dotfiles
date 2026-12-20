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
# loop in this shell, pactl with PDEATHSIG: Quickshell SIGKILLs only this process on a
# reload, and a pipeline here left "pactl subscribe" and the loop running after it
re='on (sink|server) '
while read -r line; do
    [[ $line =~ $re ]] && show
done < <(exec setpriv --pdeathsig TERM pactl subscribe 2>/dev/null)
