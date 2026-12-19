#!/usr/bin/env bash
# Step 42 — make Hyprland render on the Intel iGPU and use the NVIDIA dGPU only
# for the outputs wired to it (external DP/HDMI on the P15).
#
# /dev/dri/cardN numbering is not stable across boots, and AQ_DRM_DEVICES uses
# ':' as separator (so /dev/dri/by-path/... cannot be used). This adds udev
# symlinks /dev/dri/intel-igpu and /dev/dri/nvidia-dgpu keyed on PCI address,
# then writes ~/.config/hypr/gpu.conf (sourced by hyprland.conf).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

IGPU_PCI="${IGPU_PCI:-0000:00:02.0}"
DGPU_PCI="${DGPU_PCI:-0000:01:00.0}"
RULE=/etc/udev/rules.d/61-hnp-gpu-symlinks.rules
GPU_CONF="$HOME/.config/hypr/gpu.conf"

for pci in "$IGPU_PCI" "$DGPU_PCI"; do
    [ -e "/sys/bus/pci/devices/$pci/drm" ] || die "no DRM device at PCI $pci (check: ls -l /dev/dri/by-path)"
done

log "Writing $RULE (sudo)"
sudo tee "$RULE" >/dev/null <<RULES
# hnp-dotfiles: stable names for Hyprland's AQ_DRM_DEVICES
KERNEL=="card*", SUBSYSTEM=="drm", KERNELS=="$IGPU_PCI", SYMLINK+="dri/intel-igpu"
KERNEL=="card*", SUBSYSTEM=="drm", KERNELS=="$DGPU_PCI", SYMLINK+="dri/nvidia-dgpu"
RULES
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=drm --action=change
sleep 1
ls -l /dev/dri/intel-igpu /dev/dri/nvidia-dgpu || die "udev symlinks did not appear"

mkdir -p "$(dirname "$GPU_CONF")"
cat > "$GPU_CONF" <<CONF
# written by scripts/42-hyprland-gpu.sh — render on the iGPU, dGPU for its outputs
env = AQ_DRM_DEVICES,/dev/dri/intel-igpu:/dev/dri/nvidia-dgpu
CONF
ok "wrote $GPU_CONF"
