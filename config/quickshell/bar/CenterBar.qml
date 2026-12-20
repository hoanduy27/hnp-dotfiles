import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-center]: top, offset-y 1, height 18, Tahoma 10.
// modules-right = backlight memory cpu filesystem battery power (wlan: StatusPills.qml).
// Was 35 %-72 %; now it ends 8 px left of the status pills and starts at 35 %, or
// further left when its modules need the room (services/BarLayout.qml).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.width >= modelData.height   // portrait monitors get VTopBar/VBottomBar
    color: "transparent"
    anchors { top: true; left: true }
    readonly property real rightEnd: (BarLayout.groupLeft[modelData.name] ?? Math.round(modelData.width * 0.72) + 8) - 8
    readonly property real leftStart: BarLayout.centerLeft(modelData.name, modelData.width)
    margins { top: 1; left: bar.leftStart }
    implicitWidth: Math.max(1, Math.round(bar.rightEnd - bar.leftStart))
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"
    // the whole bar takes input, transparent part included, as polybar's X11 window did:
    // its empty part runs the bar actions (show-apps, alacritty, previous/next desktop)

    Rounded {
        BarArea {}
        Row {
            id: modules
            onImplicitWidthChanged: BarLayout.setCenterWidth(bar.modelData.name, implicitWidth)
            Component.onCompleted: BarLayout.setCenterWidth(bar.modelData.name, implicitWidth)
            anchors.right: parent.right
            height: parent.height
            spacing: Theme.padUnit
            Backlight {}
            Memory {}
            Cpu {}
            Filesystem {}
            Battery {}
            Power {}
        }
    }
}
