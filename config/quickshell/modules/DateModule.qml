import QtQuick
import Quickshell
import qs

// internal/date: "%b %d, %H:%M", black on white; click opens the yad calendar
Module {
    id: root
    property real size: 9
    property bool vertical: false   // config_vertical: no calendar click
    color: Theme.white
    padding: 2
    leftAction: vertical ? null : () => Quickshell.execDetached([Theme.scripts + "/calendar.sh", "--popup"])
    SystemClock { id: clock; precision: SystemClock.Minutes }
    BarText { size: root.size; color: Theme.black; label: Qt.formatDateTime(clock.date, "MMM dd, HH:mm") }
}
