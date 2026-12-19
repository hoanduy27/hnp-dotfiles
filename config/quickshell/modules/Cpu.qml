import QtQuick
import Quickshell
import qs
import qs.services

// internal/cpu: " <percentage-sum>% <bar-load>"
Module {
    id: root
    property real size: 10
    property bool vertical: false
    color: Theme.background
    padding: 1
    readonly property int filled: Math.round(Sys.cpuLoad * 4 / 100)
    leftAction: () => vertical ? Quickshell.execDetached(["alacritty", "-e", "htop"]) : Theme.popupTerm(["htop"])
    BarText { size: root.size; color: Theme.primary; text: " " }
    BarText { size: root.size; text: Sys.cpuSum + "% " }
    BarText { size: root.size; color: "#a3be8c"; text: "▰".repeat(root.filled) }
    BarText { size: root.size; text: "▱".repeat(4 - root.filled) }
}
