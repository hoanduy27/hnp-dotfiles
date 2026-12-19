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
| plank | `config/quickshell/Dock.qml` (same dock settings) |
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

## bspwm behaviour on Hyprland

Hyprland has no bspwm node tree, flags or monocle layout, so those parts are
emulated by `config/hypr/scripts`. All sxhkd bindings are bound:

| sxhkd | Emulation |
|---|---|
| `super + {1-0}` / `+ shift` (`^N`) | `ws-nth.sh`: Nth desktop in bspwm order (laptop panel first, pinned desktops and the trailing empty one included) |
| `super + w` (`node -c`) | `node.sh close`: locked windows are not closed |
| `super + ctrl + {m,x,y,z}`, `super + i` | `node.sh flag`: Hyprland window tags `marked` / `locked` / `sticky` / `private` |
| `super + y` (marked → preselection) | `node.sh send-marked`: re-inserts the newest marked window at the preselected window |
| `super + g` (swap with biggest) | `node.sh swap-biggest` |
| `super + {b,comma,period}` (`@brother/@first/@second`) | `tree.py`: dwindle tree rebuilt from window geometry. `@first`/`@second` from a window do nothing, as in bspwm. |
| `super + o` (older, history off) | `node.sh older`: walks Hyprland's focus history without recording the walk |
| `super + {t,shift + t,s,f}` (`node -t`) | `node.sh state`: sets the state, does not toggle |
| `super + ctrl + {h,j,k,l}`, `{1-9}`, `space` | `presel.sh`: dwindle preselection tied to the window it was made on. The ratio is applied to the inserted window. The same direction twice cancels. |
| `super + m` (monocle) | `monocle.sh`: the focused window is kept maximized over the others |
| `super + [`, `]`, scroll, `ctrl + alt + ←/→` | `ws-cycle.sh`: dynamic desktops with one empty trailing desktop |

`bspwmd.sh` (started from `hyprland.conf`) handles the event-driven parts:
- sticky windows follow their monitor's desktop;
- monocle keeps new and focused windows maximized;
- preselection is disarmed while focus is elsewhere;
- new windows never split a private window;
- `gimp` stays on the last monitor.

Dwindle is set to split the focused window (`use_active_for_splits`), with the
new window on the right or bottom (`force_split = 2`), like bspwm's
`second_child` polarity.

Other parts of the old session:
- **plank** is X11-only, so `config/quickshell/Dock.qml` replaces it with the
  same settings: eDP-1, top, centered, autohide, 48 px icons, transparent
  theme, the plank launchers in plank's order plus running apps.
- **Portrait monitors** get the `config_vertical` bars (`bar/VTopBar.qml`,
  `bar/VBottomBar.qml`) with that file's module variants.
- **`phone-desktop`** (in `~/.local/bin`, not in this repo) uses
  `hyprctl sendshortcut` under Hyprland and xdotool under X11.
- **conky** runs with the same config, switched to Wayland output.

- **Preselection feedback** is drawn by `config/quickshell/PreselFeedback.qml`
  in bspwm's default `presel_feedback_color` (#f4d775).
- **Dock right-click** gives plank's item menu: the app's own actions, Keep in
  Dock (writes plank's launcher files, so plank under X11 sees the same dock),
  the open windows, Close All.
- **Duplicate sxhkd keys** (`super + p`, `super + i` are each defined twice):
  sxhkd keeps hotkeys in file order and runs the first match, so the first
  definition is the one bound here.

Where it can still differ:
- `tree.py` follows the split order from `bspwmd.sh`'s log, including windows
  dropped with `super + drag` (non-consuming `bindn`/`bindrn` next to the
  `bindm`) and windows sent to another desktop (`movewindowv2`). A moved window
  is relinked to the neighbour it fills a rectangle with. If two neighbours
  qualify and the cursor can't separate them, the most recently focused one is
  taken.
- Everything here was checked with `--verify-config`, a headless Quickshell
  load and a fake `hyprctl`; check it on the first real login.

---

The Dell Inspiron 5570 setup (Debian 13, bspwm + eww) and the shared zsh /
neovim docs live on branch `dell-ins5570/debian13-bspwm-eww`.
