# hnp-dotfiles — Hyprland + Quickshell

> Branch `thinkpad-p15/ubuntu2604-hyprland-quickshell` targets **Ubuntu 26.04**
> on a **ThinkPad P15 Gen 1** (i7-10850H, Intel UHD + NVIDIA Quadro T2000).

A Wayland port of my bspwm + sxhkd + picom + polybar desktop. The aim is the
**same desktop behaviour**: every sxhkd shortcut, every `bspc rule`, the picom
look, and a **Quickshell** bar with the polybar layout, modules and click actions.
The bspwm session stays installed and selectable in GDM.

## What maps to what

| X11 session | Wayland session |
|---|---|
| bspwm + `bspwmrc` | Hyprland (`config/hypr/hyprland.conf`, dwindle layout) |
| sxhkd (`sxhkdrc`) | `bind` lines in `hyprland.conf` (same keys) |
| picom (rounding, blur, opacity rules, slide animations) | Hyprland `decoration`, `animations`, opacity `windowrule`s |
| polybar (`hdbar-left`, `hdbar-center`, `hdbar-bottom`) | Quickshell (`config/quickshell`) |
| `dynamic-desktops.sh` (one empty trailing desktop) | `hypr/scripts/ws-cycle.sh` + workspace module |
| `monitor-hotplug.sh` (externals left of the laptop) | `monitor = , preferred, auto-left, 1` |
| `change_wallpaper.sh` / feh | Quickshell wallpaper layer (random, every 15 min, cross-fade) |
| betterlockscreen `dimblur` | hyprlock (`hypr/hyprlock.conf`) |
| scrot / maim + slop + xclip | grim / slurp + wl-copy (`hypr/scripts/screenshot.sh`) |
| `clipboard.sh` (xclip polling) | cliphist + rofi (`hypr/scripts/clipboard.sh`) |
| `scpad` (xdo hide/show) | special workspace `scpad` (super + r) |
| `hyperwork-caps.sh` | per-device `kb_options = caps:super` |
| xinput middle-click disable | `misc:middle_click_paste = false` |
| rofi media popup + xdotool tick loop | native Quickshell popup (same 3×3 grid, live) |

### Bar

Three windows per monitor, same geometry, colours (`#005550` teal, `#55555599`)
and fonts (Tahoma + Ubuntu Nerd Font) as polybar:

| Window | Position | Modules |
|---|---|---|
| left | top, 5 %–35 % | notification · date · configure · reload · wallpaper · workspaces · window class |
| center | top, 35 %–72 %, right-aligned | backlight · wifi · memory · cpu · filesystem · battery · power |
| bottom | bottom, 35 %–85 % | bluetooth · volume · cava · now playing |

The polybar `custom/script` modules (`bluetooth.sh`, `cava.sh`,
`notification.sh`, `player-mpris-simple.sh`, power menu, calendar) are reused
as they are from `config/quickshell/scripts`. Their `%{F..}`/`%{B..}` colour
tags are rendered by `modules/PolybarText.qml`. On top of that: animated
widths, hover highlights, workspace indicator transitions, a wallpaper
cross-fade and popup fade/scale.

IPC: `qs ipc call media toggle`, `qs ipc call wallpaper random`.

## Install

```bash
git checkout thinkpad-p15/ubuntu2604-hyprland-quickshell
./install.sh            # steps 40–43
```

| Step | Script | What it does |
|---|---|---|
| 40 | `scripts/40-hyprland-packages.sh` | apt: hyprland, hyprlock, portals, grim/slurp/wl-clipboard/cliphist, bar tools, Quickshell build deps |
| 41 | `scripts/41-quickshell.sh` | build Quickshell v0.3.2 from source → `/usr/local` |
| 42 | `scripts/42-hyprland-gpu.sh` | udev symlinks `/dev/dri/{intel-igpu,nvidia-dgpu}` + `~/.config/hypr/gpu.conf` (`AQ_DRM_DEVICES`): render on Intel, NVIDIA only drives its own ports |
| 43 | `scripts/43-hyprland-deploy.sh` | link `config/hypr/*` and `config/quickshell` into `~/.config` (bspwm/polybar configs untouched) |

Then log out and pick **Hyprland** in GDM.

The steps from the Dell branch (`00`–`03`, `10`, `20`–`23`, `30`, `90`) are
still here and run only when named, e.g. `./install.sh 10`.

## Known differences from the bspwm session

Hyprland's dwindle layout has no bspwm node tree, so these sxhkd bindings
have **no equivalent** (they are listed at the bottom of the keybind section):
`super + y` (marked → preselection), `super + g` (swap with biggest),
`super + {b,comma,period}` (focus brother/first/second),
`super + ctrl + {m,x,z}` (marked/locked/private flags) and
`super + ctrl + space` (cancel preselection).

Approximations:
- `super + m` (monocle) toggles maximize (`fullscreen, 1`).
- `super + ctrl + {1-9}` sets the focused split's ratio, not a preselection ratio.
- `super + o` focuses the previous window (`focuscurrentorlast`).
- `super + {1-0}` focuses workspace *N* by id. bspwm's `^N` meant the Nth desktop in order.
- `web` / `gimp` are persistent named workspaces. `web` is on eDP-1 and `gimp` is not tied to a monitor.
- Portrait monitors get the landscape bar. `config_vertical` was not ported.
- plank (X11-only dock) is not started.
- `phone-desktop` uses xdotool and only works if scrcpy runs under XWayland.
- `conky` runs with the same config, switched to Wayland output (`hypr/conky-wayland.lua`).

---

The Dell Inspiron 5570 setup (Debian 13, bspwm + eww) and the shared zsh /
neovim docs live on branch `dell-ins5570/debian13-bspwm-eww`.
