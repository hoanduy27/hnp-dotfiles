import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-bottom]: bottom, width 50 %, offset-x 35 %, height 15
// modules-left = bluetooth pulseaudio cava nowplaying
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.width >= modelData.height   // portrait monitors get VTopBar/VBottomBar
    color: "transparent"
    // a corner anchor makes layer-shell ignore the exclusive zone: anchor the whole edge and
    // size the bar with the right margin (same surface as before)
    anchors { bottom: true; left: true; right: true }
    margins { left: Math.round(modelData.width * 0.35)
              right: modelData.width - Math.round(modelData.width * 0.35) - Math.round(modelData.width * 0.50) }
    implicitHeight: 15
    exclusiveZone: 16                  // polybar-hdbar-bottom _NET_WM_STRUT_PARTIAL bottom = 16
    WlrLayershell.namespace: "hnp-bar"

    Rounded {
        BarArea {}
        Row {
            height: parent.height
            spacing: Theme.padUnit
            Bluetooth {}
            Volume {}
            Media { padding: 3; text: Feeds.cava }
            Media { padding: 1; text: Feeds.nowplaying }
        }
    }
}
