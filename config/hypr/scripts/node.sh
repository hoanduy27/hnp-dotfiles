#!/usr/bin/env bash
# bspwm `bspc node ...` commands from sxhkdrc, emulated on Hyprland.
#   close                 bspc node -c   (locked windows are not closed)
#   flag NAME             bspc node -g NAME   (marked | locked | sticky | private; toggles)
#   state STATE           bspc node -t STATE  (sets, does not toggle: tiled pseudo_tiled floating fullscreen)
#   swap-biggest          bspc node -s biggest.window
#   swap DIR              bspc node -s DIR   (l | r | u | d)
#   send-marked           bspc node newest.marked.local -n newest.!automatic.local
#   focus PATH            bspc node -f @PATH   (brother | first | second)
#   drag-start / dropped  super + mouse drag: the dropped window takes a new place in the tree
#   older                 bspc wm -h off; bspc node older -f; bspc wm -h on
source "$(dirname "$0")/bsp-lib.sh"
cmd="${1:-}"; arg="${2:-}"
addr=$(active_addr)

# swapped windows trade places in the dwindle tree: mirror that in bspwmd's split log
log_swap() {
    [ -f "$STATE/splits" ] || return 0
    sed -i "s/\b$1\b/@SWAP@/g; s/\b$2\b/$1/g; s/@SWAP@/$2/g" "$STATE/splits"
}

case "$cmd" in
close)
    [ -n "$addr" ] || exit 0
    has_tag "$addr" locked && exit 0
    dispatch killactive
    ;;

flag)
    [ -n "$addr" ] || exit 0
    dispatch tagwindow "$arg" "address:$addr"
    if [ "$arg" = marked ]; then   # remember marking order for "newest.marked"
        if has_tag "$addr" marked; then echo "$addr" >> "$STATE/marked"
        else grep -vxF -- "$addr" "$STATE/marked" > "$STATE/marked.tmp" 2>/dev/null; mv -f "$STATE/marked.tmp" "$STATE/marked"; fi
    fi
    if [ "$arg" = sticky ]; then   # sticky floating windows also stay above tiled ones
        has_tag "$addr" sticky && echo "$addr" >> "$STATE/sticky" \
            || { grep -vxF -- "$addr" "$STATE/sticky" > "$STATE/sticky.tmp" 2>/dev/null; mv -f "$STATE/sticky.tmp" "$STATE/sticky"; }
    fi
    ;;

state)
    a=$(active); [ "$(jq -r '.address // empty' <<<"$a")" ] || exit 0
    # bspwm states are exclusive: leaving fullscreen for another state drops it
    # (back to the monocle maximize on a monocle desktop)
    if [ "$arg" != fullscreen ] && [ "$(jq '.fullscreen' <<<"$a")" = 2 ]; then
        if grep -qxF -- "$(jq -r '.workspace.id' <<<"$a")" "$STATE/monocle" 2>/dev/null; then
            dispatch fullscreenstate 1 -1
        else
            dispatch fullscreenstate 0 -1
        fi
    fi
    addr=$(jq -r '.address' <<<"$a"); floating=$(jq '.floating' <<<"$a")
    case "$arg" in
        tiled|pseudo_tiled)
            # back to the place in the tree it floated from (bspwm keeps floating windows there)
            spot=$(grep "^$addr " "$STATE/floatspot" 2>/dev/null | tail -1)
            sed -i "/^$addr /d" "$STATE/floatspot" 2>/dev/null
            read -r _ sib dir ratio <<<"$spot"
            if [ "$floating" = true ] && [ -n "$sib" ] && clients | jq -e --arg s "$sib" --argjson w "$(jq '.workspace.id' <<<"$a")" \
                    '.[] | select(.address == $s and .workspace.id == $w and (.floating | not))' >/dev/null; then
                hyprctl --batch "dispatch focuswindow address:$sib; dispatch layoutmsg preselect $dir; dispatch settiled address:$addr; dispatch focuswindow address:$sib; dispatch splitratio exact $ratio; dispatch focuswindow address:$addr" >/dev/null
                echo "$addr $sib" >> "$STATE/splits"     # split log for tree.py, as on open
            else
                dispatch settiled
            fi
            ;;&
        floating)
            [ "$floating" = true ] || "$(dirname "$0")/tree.py" spot | sed "s/^/$addr /" >> "$STATE/floatspot"
            dispatch setfloating ;;
        fullscreen)   [ "$(jq '.fullscreen' <<<"$a")" = 2 ] || dispatch fullscreenstate 2 -1 ;;
        pseudo_tiled) [ "$(jq '.pseudo' <<<"$a")" = true ] || dispatch pseudo ;;
        tiled)        if [ "$(jq '.pseudo' <<<"$a")" = true ]; then dispatch pseudo; fi ;;
    esac
    ;;

swap-biggest)
    [ -n "$addr" ] || exit 0
    big=$(ws_tiled "$(active_ws)" | jq -r 'max_by(.size[0] * .size[1]) | .address // empty')
    [ -n "$big" ] && [ "$big" != "$addr" ] && { dispatch swapwindow "address:$big"; log_swap "$addr" "$big"; }
    ;;

drag-start)   # window under the cursor when super + button1 goes down
    read -r cx cy < <(hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"')
    clients | jq -r --argjson x "$cx" --argjson y "$cy" '
        [ .[] | select(.mapped and (.hidden | not) and .at[0] <= $x and $x < .at[0] + .size[0]
                       and .at[1] <= $y and $y < .at[1] + .size[1]) ]
        | sort_by(if .floating then 0 else 1 end) | .[0].address // empty' > "$STATE/drag.addr"
    ;;

dropped)      # button1 released: tree.py relinks the window next to where it landed
    w=$(cat "$STATE/drag.addr" 2>/dev/null); rm -f "$STATE/drag.addr"
    [ -n "$w" ] || exit 0
    read -r cx cy < <(hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"')
    echo "$w $cx $cy" >> "$STATE/reinserted"
    ;;

swap)   # the window now at our old spot is the one we swapped with
    [ -n "$addr" ] || exit 0
    at=$(active | jq -c '.at')
    dispatch swapwindow "$arg"
    other=$(clients | jq -r --arg a "$addr" --argjson at "$at" \
        '.[] | select(.address != $a and .at == $at and (.floating | not)) | .address' | head -1)
    [ -n "$other" ] && log_swap "$addr" "$other"
    ;;

send-marked)
    ws=$(active_ws)
    target=$(cat "$STATE/presel.addr" 2>/dev/null)
    [ -n "$target" ] || exit 0                     # no manual preselection
    on_ws=$(clients | jq -r --argjson w "$ws" '.[] | select(.workspace.id == $w) | .address')
    marked=""
    while read -r m; do grep -qxF -- "$m" <<<"$on_ws" && marked=$m; done < <(cat "$STATE/marked" 2>/dev/null)
    [ -n "$marked" ] && [ "$marked" != "$target" ] || exit 0
    ratio=$(cat "$STATE/presel.ratio" 2>/dev/null || echo 0.52); dir=$(cat "$STATE/presel.dir")
    # dwindle's ratio sizes the first child: r/d -> target is first, l/u -> marked is first
    case "$dir" in r|d) r=$(awk -v x="$ratio" 'BEGIN{print 2*x}') ;; *) r=$(awk -v x="$ratio" 'BEGIN{print 2*(1-x)}') ;; esac
    hyprctl --batch "dispatch focuswindow address:$target; dispatch movetoworkspacesilent special:hnp-move,address:$marked" >/dev/null
    "$(dirname "$0")/presel.sh" reapply
    rm -f "$STATE"/presel.*                        # the preselection is used up
    echo "$marked $target" >> "$STATE/splits"      # split log for tree.py, as on open
    # bspc node -n leaves the focus where it was
    hyprctl --batch "dispatch movetoworkspacesilent $ws,address:$marked; dispatch focuswindow address:$target; dispatch splitratio exact $r; dispatch focuswindow address:${addr:-$target}" >/dev/null
    ;;

focus)
    exec "$(dirname "$0")/tree.py" "$arg"
    ;;

older)
    # Walk back through focus history without recording the walk (bspwm -h off).
    snap="$STATE/history.snap"; idx="$STATE/history.idx"
    if [ -f "$snap" ] && [ "$addr" = "$(sed -n "$(( $(cat "$idx") + 1 ))p" "$snap")" ]; then
        i=$(( $(cat "$idx") + 1 ))
    else
        clients | jq -r '[ .[] | select(.mapped and .focusHistoryID >= 0) ] | sort_by(.focusHistoryID) | .[].address' > "$snap"
        i=1
    fi
    target=$(sed -n "$(( i + 1 ))p" "$snap")
    [ -n "$target" ] || exit 0
    echo "$i" > "$idx"
    dispatch focuswindow "address:$target"
    ;;

*) echo "usage: $0 close|flag|state|swap-biggest|swap|drag-start|dropped|send-marked|focus|older" >&2; exit 1 ;;
esac
