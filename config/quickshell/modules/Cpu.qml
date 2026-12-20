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
    // polybar progressbar (src/drawtypes/progressbar.cpp): bar-load-width = 4 but a defined
    // indicator takes one cell (m_width--), fill = round(load * width / 100); colours are read
    // as a list foreground-0, -1, ... so only foreground-0 (#a3be8c) exists in this config
    readonly property int cells: 3
    readonly property int filled: Math.min(cells, Math.floor(Sys.cpuLoad * cells / 100 + 0.5))
    leftAction: () => vertical ? Quickshell.execDetached(["alacritty", "-e", "htop"]) : Theme.popupTerm(["htop"], "htop")
    BarText { size: root.size; color: Theme.primary; label: "\uf4bc " }   // polybar format-prefix
    BarText { size: root.size; label: Sys.cpuSum + "% " }
    BarText { size: root.size; color: "#a3be8c"; label: "▰".repeat(root.filled) }
    BarText { size: root.size; label: "▱".repeat(root.cells - root.filled) }
}
