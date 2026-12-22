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
| `dynamic-desktops.sh` + `monitor-hotplug.sh` desktops | `hypr/scripts/desktops.sh` (creation order, one empty desktop per monitor) |
| `monitor-hotplug.sh` (externals left of the laptop) | `monitor = , preferred, auto-left, 1` |
| `change_wallpaper.sh` / feh | Quickshell wallpaper layer (random, every 15 min, super + alt + w or settings → Make up!; the new image fades in over 0.8 s) |
| sleep | ctrl + shift + Escape locks, then suspends (`lock-suspend.sh`); `hypridle` (`hypr/hypridle.conf`) locks before every other suspend too (lid close, `systemctl suspend`, the power menu's Suspend, which ran `systemctl hibernate` before: hibernation cannot resume here, swap is smaller than RAM and there is no `resume=`) |
| dunst | Quickshell is the notification daemon (`services/Notifs.qml`; Hyprland masks dunst's unit until reboot, bspwm still starts dunst itself): toasts top left of the focused monitor, under the bell (`Toasts.qml`; app timeout or 6 s, hover holds, critical stays; at most 4), and a centre on the bell (`popups/NotificationCard.qml`): app icon, app · time, summary, body, action buttons that still work later, click = default action, × = dismiss, Clear all, a switch for Do Not Disturb (toasts off except critical; remembered in `~/.local/state/hnp/notifs.json`) |
| idle (new) | settings (gear) → Screen: after how many minutes of inactivity to dim, lock, turn the screens off and suspend, separately plugged in and on battery (defaults: plugged in 4 / 5 / 6 min / never, on battery 2 / 3 / 4 / 15 min). Saved in `~/.config/hnp/idle.json`; `hypr/scripts/idle.sh apply` turns it into hypridle's config (`~/.cache/hnp/hypridle.conf` = `hypr/hypridle.conf` + one listener per timeout) and restarts it; each listener checks the power source when it fires. A playing video or call still pauses the timers |
| betterlockscreen `dimblur` | hyprlock (`hypr/hyprlock.conf`) via `hypr/scripts/lock.sh`: a random wallpaper from `~/Pictures/Wallpapers` (JPEG/PNG/WebP; hyprlock cannot read AVIF), blurred and dimmed, with a OneUI-style media pill (round cover | title, artist, time bar, clickable prev/play-pause/next; `hypr/scripts/lock-media.sh`) |
| scrot / maim + slop + xclip | grim / slurp + wl-copy (`hypr/scripts/screenshot.sh`) |
| `clipboard.sh` (xclip polling) | cliphist + rofi (`hypr/scripts/clipboard.sh`) |
| `scpad` (xdo hide/show) | `hypr/scripts/scpad.sh` (super + r): hidden on the never-shown special workspace `scpad`, shown on the focused desktop |
| ibus (Unikey, Mozc; `ibus-daemon -rxRd`) | fcitx5 with the same engines (`config/fcitx5`, started by `hyprland.conf`) |
| plank | `config/quickshell/Dock.qml` (same dock settings) |
| `hyperwork-caps.sh` | per-device `kb_options = caps:super` |
| xinput middle-click disable | `misc:middle_click_paste = false` |
| rofi media popup + xdotool tick loop | media pill (bottom) + details card (`bar/MediaPill.qml`, `popups/MediaCard.qml`) |

### Bar

Three windows per monitor, same geometry, colours (`#005550` teal, `#55555599`)
and fonts as polybar. polybar's `font-0/1/2` fallback chain (Tahoma → Ubuntu
Nerd Font → Noto Sans CJK JP) is applied per glyph: `modules/BarText.qml` draws
each run as rich text with that CSS `font-family` list (QML's `font.family`
takes one family, and Qt's own fallback took the Nerd Font icons from
JetBrainsMono NL and Nimbus Sans: narrower icons, a different RAM glyph). The
fontconfig rule `config/fontconfig/conf.d/60-hnp-bar-fallback.conf` gives other
Qt text the same order. The bars and the dock keep picom's 10 px corners and
0.85 opacity, a translucent background and blur behind them (`hnp-bar-blur` layer rule; strength = `decoration:blur`). The bars reserve
19 px at the top and 19 px at the bottom (the media pill; the old bottom bar's bluetooth and volume moved to the top):

| Window | Position | Modules |
|---|---|---|
| left | top, 5 %–35 % | notification bell (click: notification centre, middle: Do Not Disturb, right: clear all) · date · settings (dropdown: Rice = open the config, Cook = reload, Make up! = new wallpaper, Screen = idle settings) · workspaces · window class |
| connectivity pills | top, centred; one pill each, 6 px apart; keeps its widest width so it doesn't wobble as wifi speeds change | wifi · bluetooth. Bluetooth is live from BlueZ: `󰂱 <device> (battery %)`, `󰂯 _no device_`, `󰂲 off` in grey (on = any of the controllers is on; the card's switch powers all of them); right-click cycles connected devices |
| resources | top right, ending at 95 %; keeps its widest width | backlight (click: brightness card: brightness, blue light filter on/off + strength 6500–2500 K via gammastep) · memory (GiB) · cpu · filesystem · battery (click: battery card like GNOME's Power panel: Battery mode on battery / plugged in, Efficient / Balanced / Optimized = low-power / balanced / performance; Maximize Charge or Preserve Battery Health (their descriptions behind an (i) button), and where charging stops: 60–90 % (charging again 5 % below) or Custom: stop at 50–100 %, charge again below any lower value) · power |
| volume + media | bottom, the pair centred at 75 % (halfway between the middle and the right edge), 6 px apart; 19 px stay reserved at the bottom so windows don't jump when players come and go; the media card opens above its pill | volume · media pill (see below; hidden with no player) |

The polybar `custom/script` modules (`bluetooth.sh` on portrait bars, `cava.sh`,
`player-mpris-simple.sh`, power menu, calendar) are reused
as they are from `config/quickshell/scripts`. Their `%{F..}`/`%{B..}` colour
tags are rendered by `modules/PolybarText.qml`. Like polybar, the bar redraws
at once: no width, colour or hover animations. The dock's hover is plank's: the
icon lightens by 0.2 over 150 ms (`shaders/lighten.frag`, Cairo ADD), with no zoom
(`zoom-enabled` is off).

### Animations

`config/picom/picom.conf` as picom 12.5 reads it (a trigger listed twice keeps its
first script, so `open`/`close` are the slides and the last entry only adds
`geometry`):

| picom | Hyprland |
|---|---|
| open/show: `slide-in` up, 0.3 s, `cubic-bezier(0.24,0.64,0.79,0.98)` | `windowsIn`/`layersIn` `slide top`, same curve and time |
| close/hide: `slide-out` down, 0.5 s, `cubic-bezier(0.21,0.02,0.76,0.36)` | `windowsOut`/`layersOut` `slide bottom`, same curve and time |
| `geometry-change` 0.3 s, `cubic-bezier(0.07,0.65,0,1)` | `windowsMove` |
| desktop switch (bspwm unmaps: hide on the old windows, show on the new) | `workspacesOut`/`workspacesIn` `slidevert top`: always downward, 0.5 s / 0.3 s |
| opacity-rule focus change: linear fade, `fade-delta 5` | `fadeSwitch` 0.17 s, linear |

Every X window got these: polybar, plank, rofi, dunst, the presel feedback, GTK
menus. The wallpaper (root window) and border colours never animated, so they
don't here. picom clips a sliding window to its own box; Hyprland can't, so the
window slides from the monitor edge and fades on the same curve, which keeps the
visible amount close to picom's wipe. A window sent to another desktop and xdg
popups (menus) only fade, as Hyprland has no slide for them.

### Media

A pill in the top-right corner (5 % from the edge, like hdbar-left on the other
side) replaces cava and nowplaying in the bottom bar: player logo, the cava
equalizer, `Title - Artist`, and previous / play-pause / next. Clicking the logo,
equalizer or title opens the details card under it (ctrl+alt+m opens it on the
focused monitor): player name, cover, title and artist, position with a seek bar,
loop / previous / play / next / shuffle, and the equalizer at the bottom. The
cover and the title jump to the player's window. Esc or a click outside closes
it; Space plays/pauses, Left/Right seek 5 s, N/P next/previous. Controls the
player doesn't support are greyed out. Portrait monitors keep cava and
nowplaying in their bottom bar (their top bar spans the whole width).

**Bluetooth and Wi-Fi cards.** Clicking the bar's bluetooth or wifi module opens a
card (`popups/BluetoothCard.qml`, `popups/WifiCard.qml`, drawn by Quickshell from BlueZ
and NetworkManager) instead of a terminal:
- bluetooth: on/off switch, scan button, paired devices with battery (click = connect /
  disconnect) and, while scanning, new devices (click = pair, trust and connect);
- wifi: on/off switch, rescan, networks with signal and a lock for secured ones,
  connected first, then saved (click = connect / disconnect; a new secured network
  asks for its password inline);
- "Open bluetui" / "Open nmtui" at the bottom, or middle-click the module, for the TUI.
They close on a click outside or Esc.

**Click outside to close.** While the media card or one of the bar's window
popups is open (the bluetui / nmtui terminals, the yad calendar, the power
menu), a click anywhere outside it, on any monitor, closes it
(`popups/ClickCatcher.qml`: an invisible layer with a hole over each open popup).
The click only closes: it does not also reach what is under it. The dock's
right-click menu already closed this way. Under bspwm only the calendar did
(`--close-on-unfocus`). The htop popup (cpu / ram) is left out, so it can stay
open to watch while you work; close it with `q` or super + w.

IPC: `qs ipc call media toggle|open|close`, `qs ipc call wallpaper random`.

### Input method

The X11 session's ibus doesn't speak Hyprland's input-method protocol. On Wayland
its candidate list is a separate window: it took focus mid-word (typing "nihongo"
gave "ニホg"), sat in the middle of the screen, and alacritty got no input method at
all. The Hyprland session uses **fcitx5** instead, with the same engines (US, Mozc,
Unikey; Bamboo is installed too). Its candidate list opens at the text and never
takes focus. `config/fcitx5` matches the ibus settings: one input method for every
window (`use-global-engine`), a vertical list in Sans 10, and only ibus's shortcuts.
fcitx5's own extras that would take app keys are off (Ctrl+Space, Left Shift,
Ctrl+Alt+P, the clipboard's Ctrl+; and quickphrase's Super+\`/Super+;). Ctrl+Shift+U
(Unicode input) stays, as in ibus. Super+Space is `hypr/scripts/im-switch.sh`
(ibus-style, most recent first). `GTK_IM_MODULE` is left unset so GTK apps use the
compositor protocol; Qt, SDL and XWayland apps get `fcitx` / `@im=fcitx`.

Step 43 copies these files into `~/.config/fcitx5` instead of linking them:
fcitx5 rewrites its files when it saves. It also rewrites `profile` with only the
engines it could load, so start it only after the engine packages are installed.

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
| 43 | `scripts/43-hyprland-deploy.sh` | link `config/hypr/*`, `config/quickshell`, the bar's fontconfig rule and `config/environment.d/999-hnp-path.conf` into `~/.config` (bspwm/polybar configs untouched) |
| 44 | `scripts/44-hyprland-power.sh` | gammastep (blue light filter) and `/usr/local/sbin/hnp-power` (from `scripts/system/hnp-power`) with a sudoers entry for exactly it: the battery card's power mode (TLP `PLATFORM_PROFILE_ON_AC/BAT`, `/etc/tlp.d/60-hnp-power.conf`) and charge limit (UPower's `CHARGE_LIMIT`, `/etc/udev/rules.d/61-hnp-charge-limit.rules`) |

Then log out and pick **Hyprland** in GDM.

GDM starts Wayland sessions without sourcing `~/.profile`, so `~/.cargo/bin`
(bluetui) and `~/.local/bin` were missing from the session PATH and the bluetooth
module's click did nothing. `999-hnp-path.conf` adds them through systemd's
`environment.d` (named to sort after `/etc/environment`, which resets PATH); it
also applies to the GNOME session, where those directories are harmless.

The steps from the Dell branch (`00`–`03`, `10`, `20`–`23`, `30`, `90`) are
still here and run only when named, e.g. `./install.sh 10`.

## bspwm behaviour on Hyprland

Hyprland has no bspwm node tree, flags or monocle layout, so those parts are
emulated by `config/hypr/scripts`. All sxhkd bindings are bound:

| sxhkd | Emulation |
|---|---|
| `super + {1-0}` / `+ shift` (`^N`) | `ws-nth.sh`: Nth desktop in `bspc query -D` order (monitors left to right, each monitor's desktops in creation order) |
| `super + w` (`node -c`) | `node.sh close`: locked windows are not closed |
| `super + ctrl + {m,x,y,z}`, `super + i` | `node.sh flag`: Hyprland window tags `marked` / `locked` / `sticky` / `private` |
| `super + y` (marked → preselection) | `node.sh send-marked`: re-inserts the newest marked window at the preselected window |
| `super + g` (swap with biggest) | `node.sh swap-biggest` |
| `super + {b,comma,period}` (`@brother/@first/@second`) | `tree.py`: dwindle tree rebuilt from window geometry. `@first`/`@second` from a window do nothing, as in bspwm. |
| `super + o` (older, history off) | `node.sh older`: walks Hyprland's focus history without recording the walk |
| `super + {t,shift + t,s,f}` (`node -t`) | `node.sh state`: sets the state, does not toggle. The states are exclusive (tiled leaves fullscreen), and a window tiled again goes back to its old place in the tree, as bspwm keeps floating windows in it. |
| `super + p` (`@parent -R 90`) | `tree.py rotate`: the whole parent subtree rotates, each split flipped and top/bottom halves swapped with ratio 1 − r |
| `super + alt (+ shift) + {h,j,k,l}` (`node -z`) | `tree.py resize`: moves the named side's fence; nothing happens at a screen edge. Floating windows move that edge. |
| `alt + (shift +) Tab` (`next/prev.local`) | `tree.py next/prev`: tree order (in-order leaves), wrapping; floating windows after the tiled ones |
| `super + ctrl + {h,j,k,l}`, `{1-9}`, `space` | `presel.sh`: dwindle preselection tied to the window it was made on. The ratio is applied to the inserted window. The same direction twice cancels. |
| `super + r` (scratchpad) | `scpad.sh`: the window lives on the normal desktop (sticky, floating 1080x640 centred), so the windows under it stay usable and `super + t` tiles it among them. Hiding parks it in any state; showing brings it back to the focused desktop. (A special workspace takes all input on its monitor while shown and tiles its windows only among themselves.) |
| tap `super` (new; no bspwm equivalent) | Window overview (`quickshell/Overview.qml`), on every monitor, over a blurred and dimmed screen: that monitor's desktops that have windows plus the first empty one, side by side, each a small copy of the screen with its windows as live previews at their real tiled positions (a monocle or fullscreen desktop is spread out in a grid instead, so the windows under the maximized one can be picked). Click a window = focus it, drag it onto another desktop, on this or another monitor = move it there (`node.sh to-desktop`, as bspwm inserts it); it shows on the target at once and the tiles glide to their new places (desktops appearing or going too), previews fade in over the app icon instead of starting blank, and the dragged copy fades out where it was dropped, middle-click or the hover close button = close it (locked windows stay), right-click = menu with toggles (show on all desktops, locked, private, marked; a check mark when on) and close, click a desktop = go there, scroll = previous/next desktop; keys: arrows = select a desktop (on to the other monitor at the edge), ctrl + arrows = select a window of that desktop, Enter = go to the selection; typing searches apps like GNOME (a search field at the top; the desktops give way to the matching apps, ranked by name, then keywords / description; arrows pick one, Enter or a click launches it; fcitx5 input works); Esc clears the search, then closes; click outside / tap super = close. Only a short tap opens it: super + key, super + scroll or a long hold don't (`hypr/scripts/overview-tap.sh`). |
| `alt + tab` / `alt + shift + tab` (was: next/previous window in tree order) | Windows-style switcher (`quickshell/Switcher.qml`): hold alt, tab / shift + tab walk the windows of the desktops currently shown (one per monitor) in most-recently-used order with live previews, releasing alt focuses the selected one; a quick alt + tab flips to the previous window without showing the panel. Arrows / Enter / click also pick, Esc cancels. |
| `super + tab` (was: phone-app switch, now `super + shift + tab`) | Windows' Task View: toggles the window overview (stays open, unlike the super tap). |
| drag a floating window to a screen edge (new; Windows / GNOME snap) | `hypr/scripts/snap.sh` + `quickshell/SnapPreview.qml`: while a floating window is dragged (super + drag or its title bar), an outer screen edge shows a preview of where it goes: left / right = half, corners = quarter, top = maximize (the work area, same gaps as tiled windows). Release to snap; dragging a snapped window off gives it its old size back. Edges shared with another monitor don't snap. |
| sticky + tiled | Hyprland pins only floating windows: tiling a pinned window (scratchpad, bar popups) swaps the pin for the `sticky` tag, which `bspwmd.sh` moves along with the desktop; floating it pins it again. |
| `super + space` (ibus engine switcher) | `im-switch.sh` on fcitx5 (see *Input method*): most recent first like ibus. A press goes back to the previous input method, presses within 0.4 s go further down the list; fcitx5's popup names the new one. |
| `super + m` (monocle) | `monocle.sh`: the focused window is kept maximized over the others. `gapless_monocle` is `env = HNP_GAPLESS_MONOCLE,true` in `hyprland.conf` (`false` keeps the 1 px window gap); at runtime `hyprctl keyword env HNP_GAPLESS_MONOCLE,false`, applied the next time a desktop enters monocle |
| `super + [`, `]`, scroll, `ctrl + alt + ←/→` | `ws-cycle.sh`: previous/next desktop of the monitor, in creation order, wrapping |

`desktops.sh` replaces `dynamic-desktops.sh` and the desktop part of
`monitor-hotplug.sh`. Monitor i starts with desktop `i`; `web` is appended to
the first monitor and `gimp` to the last. Each monitor keeps exactly one empty
non-pinned desktop: a new one is appended as max + 1, extra empty ones are
removed except the last, and focus goes to the monitor's most recent desktop,
as bspwm's history does. The list is kept in `$XDG_RUNTIME_DIR/hnp-bspwm/desktops`
because Hyprland has no desktop order and drops empty workspaces; the bar, `^N`
and `[`/`]` all read it.

`bspwmd.sh` (started from `hyprland.conf`) handles the event-driven parts:
- sticky windows follow their monitor's desktop;
- monocle keeps new and focused windows maximized;
- preselection is disarmed while focus is elsewhere;
- new windows never split a private window;
- the desktop list is reconciled on every window and workspace event;
- a monitor coming or going starts the desktop list over, as `monitor-hotplug.sh`
  does with `bspc monitor -d`: desktops that keep their name move to their
  monitor, every monitor shows its first desktop, and windows of desktops that
  are gone go to the focused monitor's first desktop.

Dwindle is set to split the focused window (`use_active_for_splits`), with the
new window on the right or bottom (`force_split = 2`), like bspwm's
`second_child` polarity.

Hyprland has no IPC for the dwindle tree, so `tree.py` reads it from window
geometry and, where Hyprland's own operation differs from bspwm's, *rebuilds*
it: every window but one leaves for a hidden workspace and comes back by
preselection and exact split ratio, in one `hyprctl --batch` (`bspwmd.sh`
ignores the events in between). Rotation, `node -z` on a fence without a
neighbouring window, tiling a floating window back next to a whole subtree,
`super + shift + N` and mouse drags all go through it, so the result is bspwm's
tree, not dwindle's nearest equivalent. On a monocle or fullscreen desktop the
maximized window's place is the area the others leave free; it leaves that
state during the rebuild and gets it back after, so the hidden tree changes as
in bspwm.

Mouse (bspwm `pointer_action1/3` with `super`):
- **`super + drag`** on a tiled window swaps it with each tiled window the
  pointer crosses (bspwm `move_client`); over another monitor it moves to the
  desktop shown there, beside that desktop's focused window, and goes on
  swapping there. The trees are taken when `super` goes down, the pointer path
  is recorded from Hyprland's drag start, and the drop replays it.
- **`super + right drag`** resizes; floating windows move and resize freely. **Dragging a window's border** resizes it too (new; the 2 px border plus 6 px outside it, with a resize cursor; tiled windows move the split): `resize_on_border`.
- **Floating windows** keep bspwm's floating rectangle: the first time, the
  size the app asked for, centred on its monitor; after that, where they floated
  last.

Other parts of the old session:
- **plank** is X11-only, so `config/quickshell/Dock.qml` replaces it with the
  same settings: eDP-1, top, centered, autohide, 48 px icons, transparent
  theme, the plank launchers in plank's order plus running apps.
- **Portrait monitors** get the `config_vertical` bars (`bar/VTopBar.qml`,
  `bar/VBottomBar.qml`) with that file's module variants.
- **Bar input** works as polybar's X11 windows: the whole bar takes the pointer,
  its empty part runs the bar actions (left click the window overview, as a Super tap, right click
  alacritty, wheel previous/next desktop), and a click a module has no action
  for falls through to them.
- **Dock autohide** uses plank's delays: shown 100 ms after the pointer reaches
  the top edge, hidden 200 ms after it leaves.
- **yad popups** (calendar, power menu): `yad --class` only sets the X class, so
  on Wayland they are matched as `yad` by title. The calendar has no rule, as in
  bspwm: its fixed size makes it float, centred.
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
- `tree.py` reads the tree from geometry; when several cuts fit (three windows
  side by side), `bspwmd.sh`'s split log decides. A window moved by Hyprland
  itself is relinked to the neighbour it fills a rectangle with.
- Unplugging a monitor: bspwm (`remove_unplugged_monitors` off) keeps its
  desktops on a hidden monitor, so their windows can't be reached until it comes
  back. Here they go to the focused monitor's first desktop instead, by choice:
  the windows stay reachable.
- Animations: a sliding window isn't clipped to its own box (see Animations),
  and windows sent to another desktop fade rather than slide. Only a Hyprland
  plugin could change that; kept as is by choice.
- Smaller fixes for exactness: bspwm has no maximize, so `suppress_event =
  maximize` stops apps (kitty on Wayland) from maximizing themselves; `gaps_in` is
  `0,1,1,0` for `window_gap 1` (comma-separated: Hyprland reads space-separated
  values as one number, i.e. 0); monocle desktops drop the outer gap like
  `gapless_monocle`.

Testing: a nested session (labwc headless → Hyprland 0.53.3 → a `hyprctl output
create headless` output), with keys sent through `zwp_virtual_keyboard_v1`. The
bar was compared with polybar module by module. Window geometry was compared
with bspwm to the pixel for one and two windows, preselection, monocle, rotation,
resizing and the marked-window send. Desktop order and removal, and the keys in
the table (focus/swap, flags, states, history walk, sticky, private) were
checked against bspwm's source and behaviour too. Mouse input went through
`zwp_virtual_pointer_v1`: bar clicks and wheel, popups (calendar, power menu,
htop, show-apps, media), the dock's reveal, menu and delays, and `super + drag`
swaps on one monitor and across two. A second headless output covered hotplug,
`^N` across monitors and portrait bars (monitor transform). Hyprland 0.53.3 crashes ("No pMonitor for new workspace") when its first
real output appears only after startup; on hardware the outputs are there from
the start.

---

The Dell Inspiron 5570 setup (Debian 13, bspwm + eww) and the shared zsh /
neovim docs live on branch `dell-ins5570/debian13-bspwm-eww`.
