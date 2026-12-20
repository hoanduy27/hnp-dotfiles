#!/usr/bin/env bash
# One-shot installer: runs the numbered steps in order.
# Usage:
#   ./install.sh            # run all steps
#   ./install.sh 02 03      # run only selected steps
source "$(dirname "${BASH_SOURCE[0]}")/scripts/lib.sh"

# This branch: Hyprland + Quickshell on the ThinkPad P15 Gen 1 (Ubuntu 26.04).
STEPS=(40-hyprland-packages 41-quickshell 42-hyprland-gpu 43-hyprland-deploy 44-hyprland-power)
# Steps from the Dell / bspwm + eww branch — only run when named explicitly.
EXTRA=(00-packages 01-fonts 02-eww 03-deploy 30-rofi-themes
       10-zsh
       20-neovim 21-nvim-tools 22-nvim-deploy 23-nvim-bootstrap
       90-disable-internal-keyboard)
# Optional steps — never run in "all" mode automatically; offered interactively
# at the end, or runnable explicitly by name (e.g. ./install.sh 90).
OPTIONAL=()   # 90-disable-internal-keyboard is Dell-only: see EXTRA

run_step() {
    local s="$1"
    local f="$REPO_ROOT/scripts/$s.sh"
    [ -f "$f" ] || die "no such step: $s"
    log "===== STEP $s ====="
    bash "$f"
}

resolve() {  # map "02" or "02-eww" to a full step name from STEPS+OPTIONAL
    printf '%s\n' "${STEPS[@]}" "${OPTIONAL[@]}" "${EXTRA[@]}" | grep -E "^$1(-|$)" | head -1
}

cat <<'BANNER'
  hnp-dotfiles — Hyprland + Quickshell (Ubuntu 26.04 / ThinkPad P15 Gen 1)
  Steps: 40-hyprland-packages 41-quickshell 42-hyprland-gpu 43-hyprland-deploy 44-hyprland-power
  Extra (explicit only): 00..03 bspwm/eww | 10-zsh | 20..23 neovim | 30-rofi-themes
BANNER

if [ "$#" -gt 0 ]; then
    for s in "$@"; do
        match=$(resolve "$s")
        [ -n "$match" ] || die "unknown step '$s' (have: ${STEPS[*]} ${OPTIONAL[*]} ${EXTRA[*]})"
        run_step "$match"
    done
else
    confirm "Run ALL core steps now?" || { warn "aborted"; exit 0; }
    for s in "${STEPS[@]}"; do run_step "$s"; done
    # Offer optional steps individually
    for s in "${OPTIONAL[@]}"; do
        echo
        if confirm "Optional: run '$s'?"; then run_step "$s"; else warn "skipped $s"; fi
    done
fi

echo
ok "Done. Log out and pick the 'Hyprland' session in GDM (bspwm stays available)."
echo "   Reload: super+alt+r (Hyprland), bar reload button or: qs kill; qs -d"
