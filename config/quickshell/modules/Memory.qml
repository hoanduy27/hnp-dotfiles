import QtQuick
import Quickshell
import qs
import qs.services

Module {
    id: root
    property real size: 10
    property bool vertical: false
    color: Theme.background
    padding: 1
    leftAction: () => vertical ? Quickshell.execDetached(["alacritty", "-e", "htop"]) : Theme.popupTerm(["htop"], "htop")
    BarText { size: root.size; color: Theme.primary; label: "  \uefc5 " }   // polybar format-prefix
    BarText { size: root.size; label: (Sys.memMB / 1024).toFixed(2) + " GiB" }   // Sys.memMB is MiB
}
