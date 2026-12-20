import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// wifi · bluetooth · volume as separate pills, top right, just left of the media pill
// (MediaPill.qml places it). Was: wifi in the center bar, bluetooth + volume in the
// bottom bar.
PanelWindow {
    id: bar
    required property var modelData
    property real rightMargin: 0
    screen: modelData
    color: "transparent"
    anchors { top: true; right: true }
    margins { top: 1; right: bar.rightMargin }
    // the widest the pills have been: wifi's speeds change width every second, and the
    // center and left bars would shift along with them (right-aligned inside)
    property real holdWidth: 0
    readonly property real rowWidth: row.implicitWidth
    onRowWidthChanged: if (rowWidth > holdWidth) holdWidth = Math.ceil(rowWidth)
    implicitWidth: Math.max(holdWidth, row.implicitWidth)
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"

    // where the pills start, for the center bar (services/BarLayout.qml)
    readonly property real left: modelData.width - bar.rightMargin - bar.implicitWidth
    onLeftChanged: BarLayout.setGroupLeft(modelData.name, left)
    Component.onCompleted: BarLayout.setGroupLeft(modelData.name, left)

    Row {
        id: row
        anchors.right: parent.right
        height: parent.height
        spacing: 6                        // closer than the gaps around the group
        Item {
            width: wlan.implicitWidth; height: 18
            Rounded { Wlan { id: wlan } }
        }
        Item {
            width: bt.implicitWidth; height: 18
            Rounded { Bluetooth { id: bt; size: 10; popupAbove: false } }
        }
        Item {
            width: vol.implicitWidth; height: 18
            Rounded { Volume { id: vol; size: 10 } }
        }
    }
}
