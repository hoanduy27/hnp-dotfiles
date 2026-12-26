#!/usr/bin/env bash
# Step 40 — Ubuntu 26.04 packages for the Hyprland + Quickshell session
# (ThinkPad P15 Gen 1). The bspwm/X11 session and its packages stay installed.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

APT_PKGS=(
  # compositor + its companions
  hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  hyprlock hypridle hyprpolkitagent
  # wayland replacements for scrot/maim/slop/xclip
  grim slurp wl-clipboard cliphist
  hyprpicker   # freezes the screen while selecting a region screenshot (open popups stay in it)
  # tools the bar, keybindings and popups call
  jq yad alacritty kitty rofi dunst cava playerctl brightnessctl imagemagick
  pulseaudio-utils pavucontrol htop network-manager bluez conky-all
  nwg-displays   # arrange displays (settings → Displays), writes ~/.config/hypr/monitors.conf
  fonts-noto-cjk
  # input method on Wayland: fcitx5 speaks Hyprland's input-method protocol, ibus doesn't
  # (the X11 session keeps ibus). Same engines as the ibus setup: Unikey, Mozc, Bamboo
  fcitx5 fcitx5-mozc fcitx5-unikey fcitx5-bamboo fcitx5-config-qt
  fcitx5-frontend-gtk3 fcitx5-frontend-gtk4 fcitx5-frontend-qt6
  # Quickshell build dependencies (step 41)
  build-essential cmake ninja-build pkg-config git
  qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev
  qt6-wayland-dev qt6-wayland-private-dev qt6-shadertools-dev qt6-svg-dev
  spirv-tools libcli11-dev libjemalloc-dev
  wayland-protocols libwayland-dev libdrm-dev libgbm-dev libegl-dev libvulkan-dev
  libpipewire-0.3-dev libpam0g-dev libpolkit-agent-1-dev libglib2.0-dev libxcb1-dev
  # Quickshell runtime QML modules
  qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtquick-layouts
  qml6-module-qtquick-controls qml6-module-qtquick-effects qml6-module-qtquick-shapes
  qml6-module-qtqml-workerscript qt6-wayland
  qt6-image-formats-plugins kimageformat6-plugins   # webp + avif wallpapers (feh read them natively)
)

log "Installing ${#APT_PKGS[@]} packages (sudo required)..."
sudo apt-get update
sudo apt-get install -y "${APT_PKGS[@]}"
ok "apt packages installed"
have bluetui || warn "bluetui (bar bluetooth click) is not in apt: cargo install bluetui"
