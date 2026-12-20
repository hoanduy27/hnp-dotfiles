#!/usr/bin/env bash
# bspwm behaviours that need to react to events, driven by Hyprland's socket2:
#   - sticky windows follow the monitor's focused desktop     (bspc node -g sticky)
#   - monocle desktops keep the focused / new window maximized (bspc desktop -l monocle)
#   - preselection belongs to the window it was made on; its ratio is applied
#     to the window inserted there                            (bspc node -p / -o)
#   - new windows never split a private window                (bspc node -g private)
#   - desktops reset on monitor changes, gimp on the last monitor (monitor-hotplug.sh -> desktops.sh)
#   - one empty desktop per monitor, creation order            (dynamic-desktops.sh -> desktops.sh)
# Started once from hyprland.conf.
source "$(dirname "$0")/bsp-lib.sh"
exec 9>"$STATE/bspwmd.lock"; flock -n 9 || exit 0

SOCK="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
prev_focus=""

desktops() { "$(dirname "$0")/desktops.sh" reconcile; }
history() {   # desktop focus history, for desktops.sh (bspwm's history_last_desktop)
    local mon; mon=$(hyprctl -j activeworkspace | jq -r '.monitor')
    { grep -vxF -- "$mon $1" "$STATE/desktop-history" 2>/dev/null | tail -n 50; echo "$mon $1"; } > "$STATE/desktop-history.tmp"
    mv -f "$STATE/desktop-history.tmp" "$STATE/desktop-history"
}

follow_sticky() {   # $1 = workspace id now active on its monitor
    local ws="$1" mon
    [ "$ws" -gt 0 ] 2>/dev/null || [ "${ws:0:1}" = "-" ] || return
    mon=$(hyprctl -j workspaces | jq --argjson w "$ws" '.[] | select(.id == $w) | .monitorID')
    [ -n "$mon" ] || return
    clients | jq -r --argjson m "$mon" --argjson w "$ws" '
        .[] | select(.monitor == $m and .workspace.id != $w and (.workspace.name | startswith("special:") | not)
                     and any(.tags[]?; sub("\\*$"; "") == "sticky")) | .address' |
    while read -r a; do dispatch movetoworkspacesilent "$ws,address:$a"; echo "$a"; done |
    tail -1 | { read -r last || return 0
        # the desktop had nothing to focus: focus what followed (bspwm keeps the sticky
        # window in the desktop's focus history)
        [ -n "$(active_addr)" ] || dispatch focuswindow "address:$last"; }
}

monocle_fix() {     # keep the focused window maximized on a monocle desktop
    local a; a=$(active)
    local ws; ws=$(jq '.workspace.id // empty' <<<"$a")
    [ -n "$ws" ] && grep -qxF -- "$ws" "$STATE/monocle" 2>/dev/null || return
    [ "$(jq '.floating' <<<"$a")" = false ] && [ "$(jq '.fullscreen' <<<"$a")" = 0 ] && dispatch fullscreenstate 1 -1
}

on_focus() {        # $1 = new focused address
    local a="$1" target
    target=$(cat "$STATE/presel.addr" 2>/dev/null)
    if [ -n "$target" ]; then
        if [ "$a" = "$target" ]; then "$(dirname "$0")/presel.sh" reapply
        else dispatch layoutmsg preselect x; fi
    fi
    monocle_fix
    prev_focus="$a"
}

on_open() {         # $1 = new window address
    local new="$1" target ratio dir opened_on="$prev_focus"
    # split log for tree.py: the new window became the sibling of the window it split
    [ -n "$opened_on" ] && { echo "$new $opened_on" >> "$STATE/splits"; tail -n 400 "$STATE/splits" > "$STATE/splits.tmp"; mv -f "$STATE/splits.tmp" "$STATE/splits"; }
    target=$(cat "$STATE/presel.addr" 2>/dev/null)
    if [ -n "$target" ] && [ "$opened_on" = "$target" ]; then
        ratio=$(cat "$STATE/presel.ratio" 2>/dev/null || echo 0.52); dir=$(cat "$STATE/presel.dir")
        # dwindle's ratio sizes the first child: r/d -> old window is first, l/u -> new window is first
        case "$dir" in r|d) r=$(awk -v x="$ratio" 'BEGIN{print 2*x}') ;; *) r=$(awk -v x="$ratio" 'BEGIN{print 2*(1-x)}') ;; esac
        dispatch splitratio exact "$r"
        rm -f "$STATE"/presel.*
    elif [ -n "$opened_on" ] && has_tag "$opened_on" private; then
        local ws pub
        ws=$(clients | jq --arg a "$new" '.[] | select(.address == $a) | .workspace.id')
        pub=$(ws_tiled "$ws" | jq -r --arg n "$new" '
            [ .[] | select(.address != $n and (any(.tags[]?; sub("\\*$"; "") == "private") | not)) ]
            | max_by(.size[0] * .size[1]) | .address // empty')
        if [ -n "$pub" ]; then
            hyprctl --batch "dispatch movetoworkspacesilent special:hnp-move,address:$new; dispatch focuswindow address:$pub; dispatch movetoworkspacesilent $ws,address:$new; dispatch focuswindow address:$new" >/dev/null
            sed -i "\$s/.*/$new $pub/" "$STATE/splits"
        fi
    fi
    monocle_fix
}

"$(dirname "$0")/desktops.sh" hotplug     # bspwmrc runs monitor-hotplug.sh at start too
socat -U - "UNIX-CONNECT:$SOCK" 9>&- |   # 9>&-: socat must not keep the daemon lock
    while IFS= read -r line; do
    ev=${line%%>>*}; data=${line#*>>}
    # tree.py rebuild: windows leave and come back in one batch; nothing to react to
    if [ "$ev" = custom ]; then
        case "$data" in
            hnp-rebuild-start) rebuilding=1 ;;
            hnp-rebuild-end)   rebuilding=""; on_focus "$(hyprctl -j activewindow | jq -r '.address // empty')"; desktops ;;
        esac
        continue
    fi
    [ -n "${rebuilding:-}" ] && continue
    case "$ev" in
        activewindowv2) [ "$data" != "," ] && on_focus "0x${data#0x}" ;;
        openwindow)     on_open "0x${data%%,*}"; desktops ;;
        movewindowv2)   echo "0x${data%%,*} - -" >> "$STATE/reinserted"; desktops ;;   # to another desktop: new place in the tree
        changefloatingmode)   # tiled -> floating: a super + drag started (or node.sh state made it float)
            a="0x${data%%,*}"
            if [ "${data#*,}" = 1 ]; then
                if grep -qxF -- "$a" "$STATE/float.expect" 2>/dev/null; then
                    grep -vxF -- "$a" "$STATE/float.expect" > "$STATE/float.expect.tmp"; mv -f "$STATE/float.expect.tmp" "$STATE/float.expect"
                else
                    # Hyprland lifts a dragged tiled window out of the tree: record the pointer
                    # until node.sh dropped, which replays bspwm's swaps along it
                    echo "$a" > "$STATE/drag.active"; : > "$STATE/drag.path"
                    ( end=$(( $(date +%s) + 120 ))
                      while [ -f "$STATE/drag.active" ] && [ "$(date +%s)" -lt "$end" ]; do
                          hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"' >> "$STATE/drag.path"; sleep 0.03
                      done ) 9>&- >/dev/null 2>&1 &
                fi
            fi ;;
        workspacev2)    follow_sticky "${data%%,*}"; monocle_fix; history "${data#*,}" ;;
        monitoraddedv2)   "$(dirname "$0")/desktops.sh" hotplug "+$(cut -d, -f2 <<<"$data")" ;;
        monitorremovedv2) "$(dirname "$0")/desktops.sh" hotplug "-$(cut -d, -f2 <<<"$data")" ;;
        createworkspacev2|destroyworkspacev2|moveworkspacev2) desktops ;;
        closewindow)    a="0x$data"; sed -i "/^$a /d" "$STATE/floatrect" "$STATE/floatspot" 2>/dev/null
                        for f in marked sticky; do
                            [ -f "$STATE/$f" ] && { grep -vxF -- "$a" "$STATE/$f" > "$STATE/$f.tmp"; mv -f "$STATE/$f.tmp" "$STATE/$f"; }
                        done
                        [ "$(cat "$STATE/presel.addr" 2>/dev/null)" = "$a" ] && rm -f "$STATE"/presel.*
                        desktops ;;
    esac
done
