#!/usr/bin/env bash
# Step 43 — link the Hyprland + Quickshell configs into ~/.config.
# Only touches ~/.config/hypr and ~/.config/quickshell: the bspwm, sxhkd,
# polybar and picom configs used by the X11 session are left alone.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

CFG="$HOME/.config"

# ~/.config/hypr is a real directory so the machine-local gpu.conf can live
# next to the linked files without ending up in the repo.
if [ -L "$CFG/hypr" ]; then rm -f "$CFG/hypr"; fi
mkdir -p "$CFG/hypr"
for f in hyprland.conf hyprlock.conf conky-wayland.lua scripts rofi; do
    link "$REPO_ROOT/config/hypr/$f" "$CFG/hypr/$f"
done
[ -f "$CFG/hypr/gpu.conf" ] || { echo "# run scripts/42-hyprland-gpu.sh to fill this in" > "$CFG/hypr/gpu.conf"; warn "created empty $CFG/hypr/gpu.conf (run step 42)"; }

link "$REPO_ROOT/config/quickshell" "$CFG/quickshell"

chmod +x "$REPO_ROOT"/config/hypr/scripts/*.sh "$REPO_ROOT"/config/quickshell/scripts/*.sh
ok "deploy complete — log out and pick 'Hyprland' in GDM"
