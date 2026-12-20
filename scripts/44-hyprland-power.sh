#!/usr/bin/env bash
# Step 44 — what the bar's brightness and battery cards need (sudo):
#   gammastep                 the blue light filter (Wayland gamma; hyprsunset isn't packaged)
#   /usr/local/sbin/hnp-power TLP power mode on battery / plugged in, and the charge limit
#                             (scripts/system/hnp-power, copied: root-owned, not the repo's)
#   /etc/sudoers.d/hnp-power  lets this user run exactly that helper without a password
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

USER_NAME="${SUDO_USER:-$USER}"
HELPER=/usr/local/sbin/hnp-power
SUDOERS=/etc/sudoers.d/hnp-power

log "Installing gammastep (sudo)"
sudo apt-get install -y gammastep

log "Installing $HELPER (sudo)"
sudo install -o root -g root -m 755 "$REPO_ROOT/scripts/system/hnp-power" "$HELPER"

log "Writing $SUDOERS (sudo)"
tmp=$(mktemp)
printf '# bar battery card (hnp-dotfiles scripts/44-hyprland-power.sh)\n%s ALL=(root) NOPASSWD: %s\n' "$USER_NAME" "$HELPER" > "$tmp"
sudo visudo -c -q -f "$tmp" || { rm -f "$tmp"; die "sudoers entry failed to validate"; }
sudo install -o root -g root -m 440 "$tmp" "$SUDOERS"
rm -f "$tmp"
ok "sudo -n $HELPER works for $USER_NAME"
