import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules

// [bar/hdbar-center]: top, width 37 %, offset-x 35 %, offset-y 1, height 18,
// Tahoma 10. modules-right = backlight wlan memory cpu filesystem battery power
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.width >= modelData.height   // portrait monitors get VTopBar/VBottomBar
    color: "transparent"
    anchors { top: true; left: true }
    margins { top: 1; left: Math.round(modelData.width * 0.35) }
    implicitWidth: Math.round(modelData.width * 0.37)
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"
    // the whole bar takes input, transparent part included, as polybar's X11 window did:
    // its empty part runs the bar actions (show-apps, alacritty, previous/next desktop)

    Rounded {
        BarArea {}
        Row {
            id: modules
            anchors.right: parent.right
            height: parent.height
            spacing: Theme.padUnit
            Backlight {}
            Wlan {}
            Memory {}
            Cpu {}
            Filesystem {}
            Battery {}
            Power {}
        }
    }
}
