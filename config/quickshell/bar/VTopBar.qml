import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// config_vertical [bar/hdbar-left] for portrait monitors: top, width 98 %,
// offset-x 1 %, offset-y 1, height 18, Tahoma 10.
// modules-left  = date configure reload wallpaper xworkspaces xwindow
// modules-right = backlight bluetooth wlan memory cpu filesystem battery power
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.height > modelData.width
    color: "transparent"
    // a corner anchor makes layer-shell ignore the exclusive zone: anchor the whole edge and
    // size the bar with the right margin (same surface as before)
    anchors { top: true; left: true; right: true }
    margins { top: 1; left: Math.round(modelData.width * 0.01)
              right: modelData.width - Math.round(modelData.width * 0.01) - Math.round(modelData.width * 0.98) }
    implicitHeight: 18
    exclusiveZone: 18
    WlrLayershell.namespace: "hnp-bar"

    Rounded {
        BarArea {}
        Row {
            height: parent.height
            spacing: Theme.padUnit
            DateModule { size: 10; vertical: true }
            IconButton { size: 10; icon: "󰟪"; leftAction: () => Quickshell.execDetached(["code", Quickshell.shellDir]) }
            IconButton { size: 10; icon: "󰘗"; leftAction: () => Quickshell.reload(true) }
            IconButton { size: 10; icon: "\uf03e"; leftAction: () => Wallpapers.random() }
            Workspaces { size: 10; vertical: true; screen: bar.modelData }
            WindowTitle { size: 10 }
        }
        Row {
            anchors.right: parent.right
            height: parent.height
            spacing: Theme.padUnit
            Backlight {}
            Bluetooth { size: 10; vertical: true }
            Wlan { vertical: true }
            Memory { vertical: true }
            Cpu { vertical: true }
            Filesystem {}
            Battery { vertical: true }
            Power {}
        }
    }
}
