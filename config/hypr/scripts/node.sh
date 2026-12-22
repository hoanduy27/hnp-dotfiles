#!/usr/bin/env bash
# bspwm `bspc node ...` commands from sxhkdrc, emulated on Hyprland.
#   close                 bspc node -c   (locked windows are not closed)
#   flag NAME             bspc node -g NAME   (marked | locked | sticky | private; toggles)
#   state STATE           bspc node -t STATE  (sets, does not toggle: tiled pseudo_tiled floating fullscreen)
#   swap-biggest          bspc node -s biggest.window
#   swap DIR              bspc node -s DIR   (l | r | u | d)
#   send-marked           bspc node newest.marked.local -n newest.!automatic.local
#   focus PATH            bspc node -f @PATH   (brother | first | second)
#   snapshot / dropped    super + mouse drag: a tiled window swaps with every tiled window the
#                         pointer crosses (bspwm move_client); floating windows just move
#   to-desktop ADDR SEL [follow|stay] [MON]   bspc node ADDR -d SEL [--follow]: inserted
#                         beside that desktop's focused window; follow = focus it there (its
#                         desktop shows). MON: the monitor SEL was on (the overview's drop):
#                         an empty desktop renamed meanwhile (dynamic desktops) -> MON's empty one
#   older                 bspc wm -h off; bspc node older -f; bspc wm -h on
#   NODE_ADDR=0x... node.sh close|flag NAME   act on that window instead of the focused one
#                         (the overview's close button and right-click menu)
source "$(dirname "$0")/bsp-lib.sh"
cmd="${1:-}"; arg="${2:-}"
addr=${NODE_ADDR:-$(active_addr)}

# swapped windows trade places in the dwindle tree: mirror that in bspwmd's split log
log_swap() {
    [ -f "$STATE/splits" ] || return 0
    sed -i "s/\b$1\b/@SWAP@/g; s/\b$2\b/$1/g; s/@SWAP@/$2/g" "$STATE/splits"
}

# bspwm transfer_node: a window sent to a desktop is inserted beside that desktop's focused
# window (Hyprland would use the window under the pointer). $1 address, $2 workspace selector,
# $3 window to focus afterwards (default: what Hyprland would focus).
to_desktop() {
    local a="$1" sel="$2" back="${3:-}" hint="${4:-}" all tid f src
    all=$(clients)
    tid=$(hyprctl -j workspaces | jq -r --arg s "$sel" '.[] | select((.id | tostring) == $s or "name:" + .name == $s) | .id' | head -1)
    # a desktop neither Hyprland nor the list knows (it was the empty one, renamed by
    # dynamic desktops since): Hyprland would make it on whatever monitor is focused
    if [ -z "$tid" ] && [ -n "$hint" ] && [ -z "$("$(dirname "$0")/desktops.sh" monitor "${sel#name:}")" ]; then
        local e; e=$("$(dirname "$0")/desktops.sh" empty "$hint")
        [ -n "$e" ] && { [[ $e =~ ^[0-9]+$ ]] && sel=$e || sel="name:$e"; }
        tid=$(hyprctl -j workspaces | jq -r --arg s "$sel" '.[] | select((.id | tostring) == $s or "name:" + .name == $s) | .id' | head -1)
    fi
    src=$(jq -r --arg a "$a" '.[] | select(.address == $a) | .workspace.id' <<<"$all")
    [ -n "$tid" ] && f=$(jq -r --arg a "$a" --argjson w "$tid" '[ .[] | select(.workspace.id == $w and .address != $a and .mapped
            and (.floating | not) and (.hidden | not)) ] | min_by(.focusHistoryID) | .address // empty' <<<"$all")
    if [ -z "$f" ] || jq -e --arg a "$a" '.[] | select(.address == $a) | .floating' <<<"$all" >/dev/null; then
        local name=${sel#name:} mon; mon=$("$(dirname "$0")/desktops.sh" monitor "$name")
        if [ -z "$tid" ] && [ -n "$mon" ]; then   # desktop not created yet: make it on its monitor
            hyprctl --batch "dispatch movetoworkspacesilent $sel,address:$a; dispatch moveworkspacetomonitor $sel $mon" >/dev/null
        else
            dispatch movetoworkspacesilent "$sel,address:$a"
        fi
        # asked to focus a window afterwards (follow / a drop): this path ignored it, so the
        # focus stayed behind on the old desktop
        [ -n "$back" ] && dispatch focuswindow "address:$back"
        return
    fi
    "$(dirname "$0")/tree.py" keep-float-rects "$a"     # the move makes Hyprland forget its floating size
    [ -n "$back" ] || back=$(jq -r --arg a "$a" --argjson w "$src" '[ .[] | select(.workspace.id == $w and .address != $a
            and .mapped and (.hidden | not)) ] | min_by(.focusHistoryID) | .address // empty' <<<"$all")
    local last="dispatch workspace $( [ "$src" -gt 0 ] && echo "$src" || hyprctl -j workspaces | jq -r --argjson w "$src" '.[] | select(.id == $w) | "name:" + .name')"
    [ -n "$back" ] && last="dispatch focuswindow address:$back"
    hyprctl --batch "dispatch event hnp-rebuild-start; dispatch movetoworkspacesilent special:hnp-move,address:$a; dispatch focuswindow address:$f; dispatch movetoworkspacesilent $sel,address:$a; $last; dispatch event hnp-rebuild-end" >/dev/null
    echo "$a $f" >> "$STATE/splits"     # split log for tree.py: it split the focused window there
}

case "$cmd" in
to-desktop)
    if [ "${4:-}" = follow ]; then     # (from an overview drag: the pointer must not jump, nowarp.sh)
        to_desktop "$arg" "$3" "$arg" "${5:-}"
        # the desktop it left may have been the shown one, empty now: dynamic desktops
        # switches that monitor, which focuses it and the window it had focused then
        # (maybe from before the move). Do that now, then focus the window again.
        "$(dirname "$0")/desktops.sh" reconcile
        dispatch focuswindow "address:$arg"
    else
        to_desktop "$arg" "$3" "" "${5:-}"
    fi
    ;;

close)
    [ -n "$addr" ] || exit 0
    has_tag "$addr" locked && exit 0
    if [ -n "${NODE_ADDR:-}" ]; then dispatch closewindow "address:$addr"; else dispatch killactive; fi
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
    if [ "$floating" = true ] && [ "$arg" != floating ]; then
        # bspwm floating_rectangle: where it floated last, for the next time it floats
        { grep -v "^$addr " "$STATE/floatrect" 2>/dev/null; jq -r '"\(.address) \(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])"' <<<"$a"; } > "$STATE/floatrect.tmp"
        mv -f "$STATE/floatrect.tmp" "$STATE/floatrect"
    fi
    # bspwm sticky survives state changes, but Hyprland pins only floating windows: a
    # pinned window (scratchpad, bar popups) being tiled swaps the pin for the "sticky"
    # tag (bspwmd.sh moves it along with the desktop), and floating swaps it back
    if [ "$(jq '.pinned' <<<"$a")" = true ] && [ "$arg" != floating ]; then
        dispatch pin "address:$addr"
        if has_tag "$addr" sticky; then echo "$addr keep" >> "$STATE/unpinned"
        else dispatch tagwindow +sticky "address:$addr"; echo "$addr tag" >> "$STATE/unpinned"; fi
    fi
    case "$arg" in
        tiled|pseudo_tiled)
            # back to the place in the tree it floated from (bspwm keeps floating windows there)
            spot=$(grep "^$addr " "$STATE/floatspot" 2>/dev/null | tail -1)
            sed -i "/^$addr /d" "$STATE/floatspot" 2>/dev/null
            read -r _ sib dir ratio group <<<"$spot"
            if [ "$floating" = true ] && [ -n "$group" ] && [ "$group" != "$sib" ]; then
                # it split a whole subtree: the tree is rebuilt with it beside that subtree
                "$(dirname "$0")/tree.py" retile "$addr" "$dir" "$ratio" "$group" || dispatch settiled
            elif [ "$floating" = true ] && [ -n "$sib" ] && clients | jq -e --arg s "$sib" --argjson w "$(jq '.workspace.id' <<<"$a")" \
                    '.[] | select(.address == $s and .workspace.id == $w and (.floating | not))' >/dev/null; then
                hyprctl --batch "dispatch focuswindow address:$sib; dispatch layoutmsg preselect $dir; dispatch settiled address:$addr; dispatch focuswindow address:$sib; dispatch splitratio exact $ratio; dispatch focuswindow address:$addr" >/dev/null
                echo "$addr $sib" >> "$STATE/splits"     # split log for tree.py, as on open
            else
                dispatch settiled
            fi
            ;;&
        floating)
            [ "$floating" = true ] || "$(dirname "$0")/tree.py" spot | sed "s/^/$addr /" >> "$STATE/floatspot"
            echo "$addr" >> "$STATE/float.expect"     # bspwmd.sh: not a mouse drag
            [ "$floating" = true ] && exit 0
            dispatch setfloating "address:$addr"
            if ! grep -q "^$addr " "$STATE/floatrect" 2>/dev/null; then
                # first float: the size the app asked for (rebuilds record it before moving
                # a window), its client area centred on the monitor (bspwm window_center)
                clients | jq -r --arg a "$addr" --argjson m "$(hyprctl -j monitors)" '.[] | select(.address == $a) | . as $c
                    | ($m[] | select(.id == $c.monitor)) as $mon
                    | "\($c.address) \($mon.x + (($mon.width - $c.size[0]) / 2 | floor)) \($mon.y + (($mon.height - $c.size[1]) / 2 | floor)) \($c.size[0]) \($c.size[1])"' >> "$STATE/floatrect"
            fi
            read -r _ fx fy fw fh < <(grep "^$addr " "$STATE/floatrect" | tail -1)
            hyprctl --batch "dispatch resizewindowpixel exact $fw $fh,address:$addr; dispatch movewindowpixel exact $fx $fy,address:$addr" >/dev/null
            how=$(grep "^$addr " "$STATE/unpinned" 2>/dev/null | tail -1 | cut -d' ' -f2)
            if [ -n "$how" ]; then
                sed -i "/^$addr /d" "$STATE/unpinned"
                [ "$how" = tag ] && dispatch -- tagwindow -sticky "address:$addr"   # -- : else hyprctl takes -sticky as its flag
                dispatch pin "address:$addr"
            fi ;;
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

snapshot)     # super pressed, or the layout just changed: the tree a super + drag would start from
    "$(dirname "$0")/tree.py" snapshot > "$STATE/drag.tree.tmp" && mv -f "$STATE/drag.tree.tmp" "$STATE/drag.tree"
    ;;

dropped)      # any button1 release: was it the end of a super + drag of a tiled window?
    [ -f "$STATE/drag.active" ] || exit 0
    w=$(cat "$STATE/drag.active"); rm -f "$STATE/drag.active"     # also stops bspwmd's pointer recorder
    hyprctl -j cursorpos | jq -r '"\(.x) \(.y)"' >> "$STATE/drag.path"
    sleep 0.1   # let Hyprland finish its own drop
    # same monitor: the tree from before with bspwm's swaps along the path; another monitor:
    # bspwm transfers it to that monitor's desktop, beside its focused window
    "$(dirname "$0")/tree.py" dropswap "$w" || {
        sel=$(clients | jq -r --arg a "$w" '.[] | select(.address == $a) | .workspace | if .id > 0 then (.id | tostring) else "name:" + .name end')
        to_desktop "$w" "$sel" "$w"
    }
    # desktops emptied by the drag were kept while it ran (desktops.sh is_dragging)
    [ -f "$STATE/reconcile.pending" ] && "$(dirname "$0")/desktops.sh" reconcile
    "$0" snapshot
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

*) echo "usage: $0 close|flag|state|swap-biggest|swap|snapshot|dropped|to-desktop|send-marked|focus|older" >&2; exit 1 ;;
esac

# the layout changed: a super + drag that follows starts from the new tree
case "$cmd" in swap|swap-biggest|state|send-marked|to-desktop|close) "$0" snapshot ;; esac
