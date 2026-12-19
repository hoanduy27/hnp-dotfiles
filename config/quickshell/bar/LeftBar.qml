import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules

// [bar/hdbar-left]: top, width 30 %, offset-x 5 %, offset-y 1, height 18
// modules-left = notification date configure reload wallpaper xworkspaces xwindow
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.width >= modelData.height   // portrait monitors get VTopBar/VBottomBar
    color: "transparent"
    anchors { top: true; left: true }
    margins { top: 1; left: Math.round(modelData.width * 0.05) }
    implicitWidth: Math.round(modelData.width * 0.30)
    implicitHeight: 18
    exclusiveZone: 18
    WlrLayershell.namespace: "hnp-bar"

    BarArea {}
    Row {
        height: parent.height
        spacing: Theme.padUnit          // separator = " "
        Notification {}
        DateModule {}
        IconButton { icon: "󰟪"; leftAction: () => Quickshell.execDetached(["code", Quickshell.shellDir]) }
        IconButton { icon: "󰘗"; leftAction: () => Quickshell.reload(true) }
        IconButton { icon: ""; leftAction: () => Wallpapers.random() }
        Workspaces { screen: bar.modelData }
        WindowTitle {}
    }
}
