#!/usr/bin/env bash
# super + space: switch input method the ibus way (the X11 session's ibus trigger).
# ibus keeps its engines most-recently-used first: a single press goes back to the
# previous one, further presses while the switcher is up (switcher-delay-time 400 ms)
# go deeper down the list, and the order is updated once it settles. fcitx5's own
# toggle key would always go back to the first input method (US) instead.
# fcitx5 shows its input-method popup on every change, as ibus's switcher did.
STATE="${XDG_RUNTIME_DIR:-/tmp}/hnp-im"; mkdir -p "$STATE"
PROFILE="${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile"
DELAY_MS=400

now=$(date +%s%3N)    # before asking fcitx5: right after a switch that can take ~0.4 s
cur=$(fcitx5-remote -n 2>/dev/null) || exit 0
last=$(cat "$STATE/last" 2>/dev/null || echo 0)

# the group's input methods, in profile order
mapfile -t all < <(sed -n 's/^Name=//p' "$PROFILE" | grep -vx 'Default')
mru=(); [ -f "$STATE/mru" ] && mapfile -t mru < "$STATE/mru"

if (( now - last < DELAY_MS )) && [ -s "$STATE/base" ]; then
    mapfile -t base < "$STATE/base"
    depth=$(( $(cat "$STATE/depth") + 1 ))
else
    # settle: the current input method goes first, then the rest most recent first,
    # then any the list hasn't seen yet
    base=("$cur")
    for im in "${mru[@]}" "${all[@]}"; do
        [[ " ${base[*]} " == *" $im "* ]] || { printf '%s\n' "${all[@]}" | grep -qxF -- "$im" && base+=("$im"); }
    done
    printf '%s\n' "${base[@]}" > "$STATE/mru"
    printf '%s\n' "${base[@]}" > "$STATE/base"
    depth=1
fi
(( ${#base[@]} > 1 )) || exit 0
target=${base[depth % ${#base[@]}]}
echo "$depth" > "$STATE/depth"; echo "$now" > "$STATE/last"
# the chosen one heads the list from now on
{ echo "$target"; printf '%s\n' "${base[@]}" | grep -vxF -- "$target"; } > "$STATE/mru"
fcitx5-remote -s "$target"
