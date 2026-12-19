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
#   desktops.sh list [MON]     names in bspwm order (whole session, or one monitor)
source "$(dirname "$0")/bsp-lib.sh"
LIST="$STATE/desktops"
HIST="$STATE/desktop-history"   # "MONITOR NAME" per desktop focus, newest last (bspwmd.sh)
PINNED=(gimp web)

is_pinned() { local p; for p in "${PINNED[@]}"; do [ "$1" = "$p" ] && return 0; done; return 1; }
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

    # 2. dynamic-desktops.sh reconcile_monitor, for every monitor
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
        elif [ ${#free[@]} -gt 1 ]; then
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
                batch+=("dispatch workspace $(sel "$to")")
            fi
        fi
    done

    # 3. every listed desktop opens on its monitor
    while read -r mon name; do
        is_pinned "$name" || batch+=("keyword workspace $(sel "$name"),monitor:$mon")
    done < "$LIST"
    local IFS=';'; hyprctl --batch "${batch[*]}" >/dev/null
    unset IFS
    write_json
}

case "${1:-reconcile}" in
reconcile) exec 8>"$STATE/desktops.lock"; flock 8; reconcile ;;
list)      [ -s "$LIST.json" ] || reconcile
           if [ -n "${2:-}" ]; then jq -r --arg m "$2" '.[] | select(.monitor == $m) | .name' "$LIST.json"
           else jq -r '.[].name' "$LIST.json"; fi ;;
esac
