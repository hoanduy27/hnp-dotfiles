-- Runs the normal ~/.config/conky/conky.conf, switched to Wayland output
-- (conky draws itself as a layer-shell surface; X11 own_window_* hints are
-- ignored there). Started from hyprland.conf.
dofile(os.getenv("HOME") .. "/.config/conky/conky.conf")
conky.config.out_to_x = false
conky.config.out_to_wayland = true
