import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// config_vertical [bar/hdbar-center] for portrait monitors: bottom, width 98 %,
// offset-x 1 %, offset-y 1, height 18, Tahoma 10.
// modules-right = pulseaudio cava nowplaying
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.height > modelData.width
    color: "transparent"
    // a corner anchor makes layer-shell ignore the exclusive zone: anchor the whole edge and
    // size the bar with the right margin (same surface as before)
    anchors { bottom: true; left: true; right: true }
    margins { bottom: 1; left: Math.round(modelData.width * 0.01)
              right: modelData.width - Math.round(modelData.width * 0.01) - Math.round(modelData.width * 0.98) }
    implicitHeight: 18
    exclusiveZone: 18
    WlrLayershell.namespace: "hnp-bar"

    Rounded {
        BarArea {}
        Row {
            anchors.right: parent.right
            height: parent.height
            spacing: Theme.padUnit
            Volume { size: 10; vertical: true }
            Media { size: 10; padding: 3; text: Feeds.cava; clicks: false }
            Media { size: 10; padding: 1; text: Feeds.nowplaying; popupClick: false }
        }
    }
}
