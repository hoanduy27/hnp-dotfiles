#!/bin/bash

# The loop runs in this shell and dbus-monitor gets PDEATHSIG: Quickshell SIGKILLs only
# this process on a reload, and a pipeline here used to leave dbus-monitor and the loop
# behind (one more pair per reload).
while read -r line; do
    case "$line" in
        *member=NotificationClosed*)
            read -r id_line
            read -r reason_line
            id=$(echo "$id_line" | grep -oE '[0-9]+')
            reason=$(echo "$reason_line" | grep -oE '[0-9]+')

            # reason 2 = the user actively dismissed/clicked the popup.
            # reason 1 (timeout) is left in history, since the user never saw it.
            if [ "$reason" = "2" ] && [ -n "$id" ]; then
                dunstctl history-rm "$id"
            fi
            ;;
    esac
done < <(exec setpriv --pdeathsig TERM stdbuf -oL /usr/bin/dbus-monitor --session "interface='org.freedesktop.Notifications',member='NotificationClosed'" 2>/dev/null)
