#!/usr/bin/env bash
# Step 43 — link the Hyprland + Quickshell configs into ~/.config.
# Only touches ~/.config/hypr, ~/.config/quickshell, one fontconfig rule and one
# environment.d file: the bspwm, sxhkd,
# polybar and picom configs used by the X11 session are left alone.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

CFG="$HOME/.config"

# ~/.config/hypr is a real directory so the machine-local gpu.conf can live
# next to the linked files without ending up in the repo.
if [ -L "$CFG/hypr" ]; then rm -f "$CFG/hypr"; fi
mkdir -p "$CFG/hypr"
for f in hyprland.conf hyprlock.conf hypridle.conf conky-wayland.lua scripts rofi; do
    link "$REPO_ROOT/config/hypr/$f" "$CFG/hypr/$f"
done
# nwg-displays' layout (sourced by hyprland.conf): machine-local, must exist
[ -f "$CFG/hypr/monitors.conf" ] || echo "# written by nwg-displays (settings menu -> Displays)" > "$CFG/hypr/monitors.conf"
# use display descriptions, not ports, in monitors.conf
mkdir -p "$CFG/nwg-displays"
[ -f "$CFG/nwg-displays/config" ] || echo '{ "use-desc": true }' > "$CFG/nwg-displays/config"
# kanshi's layouts per set of displays (written by hypr/scripts/display-save.py)
mkdir -p "$CFG/kanshi"
link "$REPO_ROOT/config/kanshi/config" "$CFG/kanshi/config"
[ -f "$CFG/hypr/gpu.conf" ] || { echo "# run scripts/42-hyprland-gpu.sh to fill this in" > "$CFG/hypr/gpu.conf"; warn "created empty $CFG/hypr/gpu.conf (run step 42)"; }

link "$REPO_ROOT/config/quickshell" "$CFG/quickshell"

# polybar's font-0/1/2 fallback (Tahoma -> Ubuntu Nerd Font -> Noto Sans CJK JP) for the
# Quickshell bar; it only adds fallbacks to "Tahoma", so other apps are unaffected
mkdir -p "$CFG/fontconfig/conf.d"
link "$REPO_ROOT/config/fontconfig/conf.d/60-hnp-bar-fallback.conf" "$CFG/fontconfig/conf.d/60-hnp-bar-fallback.conf"

# GDM's Wayland sessions never source ~/.profile: put ~/.cargo/bin (bluetui) and
# ~/.local/bin back on the session PATH, as the X11 session had them
mkdir -p "$CFG/environment.d"
link "$REPO_ROOT/config/environment.d/999-hnp-path.conf" "$CFG/environment.d/999-hnp-path.conf"

# fcitx5 (Hyprland's input method): copied, not linked, since fcitx5 saves its config by
# replacing the files. An existing config is kept unless it is missing a file.
mkdir -p "$CFG/fcitx5/conf"
for f in config profile conf/classicui.conf conf/unicode.conf; do
    [ -e "$CFG/fcitx5/$f" ] || cp "$REPO_ROOT/config/fcitx5/$f" "$CFG/fcitx5/$f"
done

chmod +x "$REPO_ROOT"/config/hypr/scripts/*.sh "$REPO_ROOT"/config/hypr/scripts/*.py "$REPO_ROOT"/config/quickshell/scripts/*.sh
ok "deploy complete — log out and pick 'Hyprland' in GDM"
