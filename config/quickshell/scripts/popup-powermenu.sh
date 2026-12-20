#!/bin/sh

case "$1" in
    --popup)
        yad=$(yad --class power --width 300 --entry --undecorated --title "System Logout" --image=gnome-shutdown --text "Sukoshi yasumimashou~"  --button="Oops"\!gtk-cancel:1    --button="Proceed"\!gtk-ok:0 --entry-text " Shutdown" "󰜉 Reboot" "󰒲 Suspend" "󰈆 Logout" " Lock")

        case "$yad" in
            " Shutdown")
                systemctl poweroff
                ;;
            "󰜉 Reboot")
                systemctl  reboot
                ;;
            "󰒲 Suspend")
                # was `systemctl hibernate`: swap (8 GB) is smaller than RAM and there is no
                # resume= boot option, so hibernating would not come back. Lock, then sleep.
                ~/.config/hypr/scripts/lock-suspend.sh
                ;;
            "󰈆 Logout")
                loginctl kill-user $(whoami)
                ;;
            " Lock")
                ~/.config/hypr/scripts/lock.sh
                ;;
        esac
        ;;
    *)
        echo "⏻"
        ;;
esac