import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-left]: top, width 30 %, offset-x 5 %, offset-y 1, height 18. On a narrow
// screen (services/BarLayout.qml) it grows up to the top-right part instead.
// modules-left = notification date configure reload wallpaper xworkspaces xwindow
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property bool compact: BarLayout.compact(modelData.name, modelData.width)
    color: "transparent"
    // a corner anchor makes layer-shell ignore the exclusive zone: anchor the whole edge and
    // size the bar with the right margin (same surface as before)
    anchors { top: true; left: true; right: true }
    margins { top: 1; left: Math.round(modelData.width * 0.05)
              right: compact ? Math.round(modelData.width * 0.05) + BarLayout.right(modelData.name) + BarLayout.gap
                             : modelData.width - Math.round(modelData.width * 0.05) - Math.round(modelData.width * 0.30) }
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
