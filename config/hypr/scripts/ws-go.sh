#!/usr/bin/env bash
# ws-go.sh next|prev            next / previous desktop in use on the focused monitor, in
#                               the bar's order (wraps; the empty slot is skipped)
# ws-go.sh DESKTOP [MONITOR]    that desktop (number or name), made on MONITOR if new
# The switch slides by the bar's order (desktop-nth.sh list): a later desktop comes in
# from the top (the view moves down), an earlier one from the bottom (it moves up).
# Hyprland's own slidevert picks the direction by workspace number the other way round
# (and puts the named ones first), so a fixed direction is set for each switch. No state.
d="$(dirname "$0")"
anim() {   # $1 = top | bottom
    echo "keyword animation workspacesIn,1,3,slideIn,slidevert $1; keyword animation workspacesOut,1,5,slideOut,slidevert $1"
}
case "$1" in
    next|prev)
        read -r mon cur < <(hyprctl -j monitors | jq -r '.[] | select(.focused) | "\(.name) \(.activeWorkspace
            | if .id > 0 then (.id | tostring) else "name:" + .name end)"')
        exists=$(hyprctl -j workspaces | jq -r '.[] | if .id > 0 then (.id | tostring) else "name:" + .name end')
        mapfile -t mine < <("$d/desktop-nth.sh" list | awk -v m="$mon" '$2 == m { print $1 }' | grep -xF -f <(echo "$exists"))
        [ ${#mine[@]} -gt 1 ] || exit 0
        ci=0; for i in "${!mine[@]}"; do [ "${mine[$i]}" = "$cur" ] && ci=$i; done
        if [ "$1" = next ]; then t=${mine[$(( (ci + 1) % ${#mine[@]} ))]}; a=top
        else t=${mine[$(( (ci - 1 + ${#mine[@]}) % ${#mine[@]} ))]}; a=bottom; fi
        exec hyprctl --batch "$(anim $a); dispatch workspace $t" >/dev/null ;;
    "") echo "usage: $0 next|prev|DESKTOP [MONITOR]" >&2; exit 1 ;;
esac
name="$1"
mon="${2:-$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')}"
[[ $name =~ ^[0-9]+$ ]] && sel="$name" || sel="name:$name"
cur=$(hyprctl -j monitors | jq -r --arg m "$mon" '.[] | select(.name == $m) | .activeWorkspace
        | if .id > 0 then (.id | tostring) else "name:" + .name end')
mapfile -t order < <("$d/desktop-nth.sh" list | awk '{print $1}')
ci=-1; ti=-1
for i in "${!order[@]}"; do
    [ "${order[$i]}" = "$cur" ] && ci=$i
    [ "${order[$i]}" = "$sel" ] && ti=$i
done
dir=top; [ "$ti" -ge 0 ] && [ "$ci" -ge 0 ] && [ "$ti" -lt "$ci" ] && dir=bottom
hyprctl --batch "$(anim $dir); dispatch focusmonitor $mon; dispatch workspace $sel" >/dev/null
