import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-left]: top, offset-x 2.5 % (polybar: 5 %, width 30 %), offset-y 1, height 18
// modules-left = notification date configure reload wallpaper xworkspaces xwindow
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    visible: modelData.width >= modelData.height   // portrait monitors get VTopBar/VBottomBar
    color: "transparent"
    // a corner anchor makes layer-shell ignore the exclusive zone: anchor the whole edge and
    // size the bar with the right margin (same surface as before)
    anchors { top: true; left: true; right: true }
    // 2.5 %-35 % (was 5 %: room for the status pills), shortened when the center bar needs it (services/BarLayout.qml)
    margins { top: 1; left: Math.round(modelData.width * 0.025)
              right: modelData.width - BarLayout.centerLeft(modelData.name, modelData.width) }
    implicitHeight: 18
    exclusiveZone: 18                  // + top margin 1 = polybar strut 19
    WlrLayershell.namespace: "hnp-bar"

    Rounded {
        BarArea {}
        Row {
            height: parent.height
            spacing: Theme.padUnit          // separator = " "
            Notification {}
            DateModule {}
            SettingsButton {}     // configure / reload / wallpaper, as a dropdown
            Workspaces { screen: bar.modelData }
            WindowTitle {}
        }
    }
}
