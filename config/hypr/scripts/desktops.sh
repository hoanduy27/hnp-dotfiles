#!/usr/bin/env bash
# bspwm desktops on Hyprland: ~/.config/bspwm/monitor-hotplug.sh + dynamic-desktops.sh.
#
# bspwm keeps each monitor's desktops in creation order. monitor-hotplug.sh gives
# monitor i (xrandr order) desktop "i", appends "web" to the first monitor and "gimp"
# to the last; dynamic-desktops.sh then keeps exactly one empty non-pinned desktop
# per monitor (none empty: append max+1; several empty: remove all but the last).
#
# Hyprland has no desktop order and drops empty workspaces, so the desktops live in
# $STATE/desktops ("MONITOR NAME" lines, creation order); each has a monitor rule, so
# focusing an empty one (re)creates it where bspwm had it. (Runtime persistent:false
# never downgrades a workspace in Hyprland 0.53, so persistence is left to the pinned
# ones.) $STATE/desktops.json is the same list in bspwm's global
# order (monitors left to right, like `bspc query -D`) for ws-nth.sh, ws-cycle.sh
# and the bar.
#
#   desktops.sh reconcile      sync with Hyprland and apply the dynamic-desktops rule
#   desktops.sh hotplug [±MON] a monitor came or went: start the list over, as monitor-hotplug.sh
#   desktops.sh list [MON]     names in bspwm order (whole session, or one monitor)
#   desktops.sh focus NAME     focus a desktop (made on its monitor if Hyprland has none yet)
#   desktops.sh monitor NAME   the monitor a desktop belongs to
#   desktops.sh empty MON      that monitor's empty desktop (dynamic-desktops keeps one)
source "$(dirname "$0")/bsp-lib.sh"
LIST="$STATE/desktops"
HIST="$STATE/desktop-history"   # "MONITOR NAME" per desktop focus, newest last (bspwmd.sh)
PINNED=(gimp web)

is_pinned() { local p; for p in "${PINNED[@]}"; do [ "$1" = "$p" ] && return 0; done; return 1; }
# a mouse drag in progress: a lifted tiled window (bspwmd.sh) or a floating one (snap.sh);
# ignored after 2 minutes, like their own time limits
# drag.active only while its window still floats: Hyprland lifts a dragged tiled window
# out of the tree until the drop, and bspwmd.sh, lagging behind on events, can write the
# file after the drop already removed it
is_dragging() {
    local a
    if [ -n "$(find "$STATE/snap.moving" -newermt '-120 seconds' 2>/dev/null)" ]; then return 0; fi
    [ -n "$(find "$STATE/drag.active" -newermt '-120 seconds' 2>/dev/null)" ] || return 1
    a=$(cat "$STATE/drag.active" 2>/dev/null)
    hyprctl -j clients | jq -e --arg a "$a" '.[] | select(.address == $a and .floating)' >/dev/null
}
sel()       { [[ $1 =~ ^[0-9]+$ ]] && echo "$1" || echo "name:$1"; }    # workspace selector

# monitors left to right (bspwm's monitor order here: DP-1-1 at x 0, then eDP-1)
monitors_lr() { hyprctl -j monitors | jq -r 'sort_by(.x, .id) | .[].name'; }

write_json() {
    local m
    {
        for m in $(monitors_lr); do awk -v m="$m" '$1 == m { print $1, $2 }' "$LIST"; done
    } | jq -R -s -c 'split("\n") | map(select(length > 0) | split(" ") | {monitor: .[0], name: .[1]})' \
        > "$LIST.json.tmp"
    mv -f "$LIST.json.tmp" "$LIST.json"
}

seed() {    # monitor-hotplug.sh: monitor i gets desktop i, web on the first, gimp on the last
    local mons i=1 m
    mapfile -t mons < <(hyprctl -j monitors | jq -r 'sort_by(.id) | .[].name')
    : > "$LIST"
    for m in "${mons[@]}"; do echo "$m $i" >> "$LIST"; i=$((i + 1)); done
    echo "${mons[0]} web" >> "$LIST"
    echo "${mons[-1]} gimp" >> "$LIST"
}

hotplug() {   # monitor-hotplug.sh on a monitor change: the desktop list starts over
    local ws keep=() batch=() name mon first
    ws=$(hyprctl -j workspaces | jq -c '[ .[] | select(.name | startswith("special:") | not) ]')
    seed
    # desktops that survive by name go to their monitor
    while read -r mon name; do
        jq -e --arg n "$name" '.[] | select(.name == $n)' <<<"$ws" >/dev/null && \
            batch+=("dispatch moveworkspacetomonitor $(sel "$name") $mon")
    done < "$LIST"
    # windows of desktops that are gone go to the focused monitor's first desktop
    mon=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
    first=$(awk -v m="$mon" '$1 == m { print $2; exit }' "$LIST")
    while read -r name; do
        awk -v n="$name" '$2 == n { f = 1 } END { exit !f }' "$LIST" && continue
        hyprctl -j clients | jq -r --arg n "$name" '.[] | select(.workspace.name == $n) | .address' |
            while read -r a; do echo "dispatch movetoworkspacesilent $(sel "$first"),address:$a"; done
    done < <(jq -r '.[] | select(.windows > 0) | .name' <<<"$ws") > "$STATE/hotplug.moves"
    mapfile -t -O "${#batch[@]}" batch < "$STATE/hotplug.moves"; rm -f "$STATE/hotplug.moves"
    # bspc monitor -d renames each monitor's first desktop, which stays the shown one
    local focused; focused=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
    while read -r mon; do
        batch+=("dispatch focusmonitor $mon" "dispatch workspace $(sel "$(awk -v m="$mon" '$1 == m { print $2; exit }' "$LIST")")"
                "dispatch moveworkspacetomonitor $(sel "$(awk -v m="$mon" '$1 == m { print $2; exit }' "$LIST")") $mon")
    done < <(hyprctl -j monitors | jq -r '.[].name')
    batch+=("dispatch focusmonitor $focused")
    local IFS=';'; hyprctl --batch "${batch[*]}" >/dev/null; unset IFS
    reconcile
}

reconcile() {
    [ -s "$LIST" ] || seed
    local ws mons batch=() m
    ws=$(hyprctl -j workspaces | jq -c '[ .[] | select(.name | startswith("special:") | not) | {name, monitor, windows} ]')
    mapfile -t mons < <(hyprctl -j monitors | jq -r '.[].name')

    # 1. follow Hyprland: drop gone monitors' desktops onto the first monitor (bspwm
    #    merges them into another monitor), move desktops Hyprland moved (appended,
    #    like bspc desktop -m), append workspaces we did not create
    local tmp; tmp=$(mktemp)
    while read -r mon name; do
        local now; now=$(jq -r --arg n "$name" '.[] | select(.name == $n) | .monitor' <<<"$ws")
        [ -n "$now" ] && [ "$now" != "$mon" ] && continue          # re-added below at the end
        printf '%s\n' "${mons[@]}" | grep -qxF -- "$mon" || mon=${mons[0]}
        echo "$mon $name"
    done < "$LIST" > "$tmp"
    jq -r '.[] | "\(.monitor) \(.name)"' <<<"$ws" | while read -r mon name; do
        awk -v n="$name" '$2 == n { f = 1 } END { exit !f }' "$tmp" || echo "$mon $name" >> "$tmp"
    done
    mv -f "$tmp" "$LIST"

    # 2. dynamic-desktops.sh reconcile_monitor, for every monitor. During a mouse drag no
    #    desktop is removed: removing a shown one switches that monitor's desktop, and
    #    Hyprland takes the dragged window along to it (a window dragged off its only
    #    desktop onto the other monitor got pulled back). The drop runs reconcile again.
    local dragging=""
    if is_dragging; then dragging=1; : > "$STATE/reconcile.pending"; else rm -f "$STATE/reconcile.pending"; fi
    for m in "${mons[@]}"; do
        local free=() name w
        while read -r name; do
            is_pinned "$name" && continue
            w=$(jq -r --arg n "$name" '.[] | select(.name == $n) | .windows' <<<"$ws")
            [ "${w:-0}" -eq 0 ] && free+=("$name")
        done < <(awk -v m="$m" '$1 == m { print $2 }' "$LIST")
        if [ ${#free[@]} -eq 0 ]; then
            local max; max=$(awk '$2 ~ /^[0-9]+$/ { if ($2 > x) x = $2 } END { print x + 0 }' "$LIST")
            echo "$m $((max + 1))" >> "$LIST"
        elif [ ${#free[@]} -gt 1 ] && [ -z "$dragging" ]; then
            local keep=${free[-1]} f active gone=0
            active=$(hyprctl -j monitors | jq -r --arg m "$m" '.[] | select(.name == $m) | .activeWorkspace.name')
            for f in "${free[@]}"; do
                [ "$f" = "$keep" ] && continue
                awk -v n="$f" '$2 != n' "$LIST" > "$LIST.tmp" && mv -f "$LIST.tmp" "$LIST"
                [ "$f" = "$active" ] && gone=1
                # a desktop made later under this name starts tiled, like a new bspwm desktop
                if [[ $f =~ ^[0-9]+$ ]] && grep -qxF -- "$f" "$STATE/monocle" 2>/dev/null; then
                    grep -vxF -- "$f" "$STATE/monocle" > "$STATE/monocle.tmp"; mv -f "$STATE/monocle.tmp" "$STATE/monocle"
                    batch+=("keyword workspace $f,gapsout:1")
                fi
            done
            # bspc desktop -r on the focused desktop: bspwm focuses the monitor's most
            # recent desktop in its focus history (history_last_desktop), else its first
            if [ "$gone" = 1 ]; then
                local to
                to=$(tac "$HIST" 2>/dev/null | awk -v m="$m" 'NR == FNR { if ($1 == m) ok[$2] = 1; next }
                        $1 == m && ($2 in ok) { print $2; exit }' "$LIST" -)
                [ -n "$to" ] || to=$(awk -v m="$m" '$1 == m { print $2; exit }' "$LIST")
                # `workspace` also focuses that monitor: on another monitor than the focused
                # one, give the focus back (a window just moved there keeps it)
                local fmon fwin
                fmon=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
                if [ "$fmon" = "$m" ]; then
                    batch+=("dispatch workspace $(sel "$to")")
                else
                    fwin=$(hyprctl -j activewindow | jq -r '.address // empty')
                    batch+=("dispatch focusmonitor $m" "dispatch workspace $(sel "$to")")
                    if [ -n "$fwin" ]; then batch+=("dispatch focuswindow address:$fwin"); else batch+=("dispatch focusmonitor $fmon"); fi
                fi
            fi
        fi
    done

    # (no workspace monitor rules: Hyprland keeps the first monitor a rule ever named, so
    #  desktops not created yet are made on their monitor by `desktops.sh focus` / node.sh)
    if [ ${#batch[@]} -gt 0 ]; then local IFS=';'; hyprctl --batch "${batch[*]}" >/dev/null; fi
    unset IFS
    write_json
}

case "${1:-reconcile}" in
reconcile) exec 8>"$STATE/desktops.lock"; flock 8; reconcile ;;
hotplug)   # [+NAME|-NAME]: wait until Hyprland lists (or drops) the monitor the event named
           for _ in $(seq 20); do
               case "$2" in
                   +*) hyprctl -j monitors | jq -e --arg m "${2#+}" '.[] | select(.name == $m)' >/dev/null && break ;;
                   -*) hyprctl -j monitors | jq -e --arg m "${2#-}" '.[] | select(.name == $m)' >/dev/null || break ;;
                   *)  break ;;
               esac
               sleep 0.1
           done
           exec 8>"$STATE/desktops.lock"; flock 8; hotplug ;;
focus)     # focus a desktop; one Hyprland has not created yet is made on its own monitor
           [ -s "$LIST" ] || reconcile
           mon=$(awk -v n="$2" '$2 == n { print $1; exit }' "$LIST")
           if [ -z "$mon" ] || hyprctl -j workspaces | jq -e --arg n "$2" '.[] | select(.name == $n)' >/dev/null; then
               hyprctl dispatch workspace "$(sel "$2")" >/dev/null
           else
               hyprctl --batch "dispatch focusmonitor $mon; dispatch workspace $(sel "$2")" >/dev/null
           fi ;;
monitor)   awk -v n="$2" '$2 == n { print $1; exit }' "$LIST" ;;
empty)     # the last non-pinned desktop of MON without windows
           ws=$(hyprctl -j workspaces)
           awk -v m="$2" '$1 == m { print $2 }' "$LIST" | while read -r n; do
               is_pinned "$n" && continue
               w=$(jq -r --arg n "$n" '.[] | select(.name == $n) | .windows' <<<"$ws")
               [ "${w:-0}" -eq 0 ] && echo "$n"
           done | tail -1 ;;
list)      [ -s "$LIST.json" ] || reconcile
           if [ -n "${2:-}" ]; then jq -r --arg m "$2" '.[] | select(.monitor == $m) | .name' "$LIST.json"
           else jq -r '.[].name' "$LIST.json"; fi ;;
esac
