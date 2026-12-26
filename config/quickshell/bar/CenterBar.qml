import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-center]: top, offset-y 1, height 18, Tahoma 10.
// modules-right = backlight memory cpu filesystem battery power (wlan: StatusPills.qml).
// Now the top-right corner, ending at 95 % (the wifi / bluetooth pills are centred).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    color: "transparent"
    anchors { top: true; right: true }
    margins { top: 1; right: Math.round(modelData.width * 0.05) }
    // the widest it has been (cpu / memory numbers change width every few seconds): its
    // left end doesn't jitter
    property real holdWidth: 0
    readonly property real rowWidth: modules.implicitWidth
    onRowWidthChanged: if (rowWidth > holdWidth) holdWidth = Math.ceil(rowWidth)
    readonly property real barWidth: Math.max(1, holdWidth, modules.implicitWidth)
    implicitWidth: barWidth
    onBarWidthChanged: BarLayout.setRight(modelData.name, barWidth)   // the left part stops before it on narrow screens
    Component.onCompleted: BarLayout.setRight(modelData.name, barWidth)
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"
    // the whole bar takes input, transparent part included, as polybar's X11 window did:
    // its empty part runs the bar actions (overview, alacritty, previous/next desktop)

    Rounded {
        BarArea {}
        Row {
            id: modules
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
