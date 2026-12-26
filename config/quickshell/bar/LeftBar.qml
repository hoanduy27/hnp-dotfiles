import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// [bar/hdbar-left]: top, width 30 %, offset-x 5 %, offset-y 1, height 18. On a narrow
// screen (services/BarLayout.qml) it grows up to the top-right part instead.
// modules-left = notification date configure reload wallpaper xworkspaces xwindow
//
// The window spans 5 % .. 95 % of the top edge, sized by the compositor (so it follows a
// rotated or resized screen by itself) and reserving the strip windows keep clear of. The
// bar is an item inside it, sized by its contents' room; the rest is transparent and takes
// no input. The bar's width isn't the window's: on a narrow screen it depends on the
// top-right part, which settles wider after the first layout, and a layer window here grew
// but never shrank (it kept overlapping that part), while an item's width always follows.
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property bool compact: BarLayout.compact(modelData.name, modelData.width)
    readonly property real rightPart: BarLayout.rightWidth[modelData.name] ?? 0
    readonly property int edge: Math.round(modelData.width * 0.05)
    // 30 %, or on a narrow screen up to the top-right part (BarLayout.gap before it)
    readonly property real barWidth: Math.max(1, compact
        ? modelData.width - 2 * edge - rightPart - BarLayout.gap
        : Math.round(modelData.width * 0.30))
    color: "transparent"
    anchors { top: true; left: true; right: true }
    margins { top: 1; left: edge; right: edge }
    implicitHeight: 18
    exclusiveZone: 18                  // + top margin 1 = polybar strut 19
    mask: Region { item: content }
    WlrLayershell.namespace: "hnp-bar"

    Item {
        id: content
        width: bar.barWidth
        height: parent.height
        clip: true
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
}
