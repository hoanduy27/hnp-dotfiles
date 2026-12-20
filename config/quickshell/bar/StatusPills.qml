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
    implicitWidth: row.implicitWidth
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"

    // where the pills start, for the center bar (services/BarLayout.qml)
    readonly property real left: modelData.width - bar.rightMargin - row.implicitWidth
    onLeftChanged: BarLayout.setGroupLeft(modelData.name, left)
    Component.onCompleted: BarLayout.setGroupLeft(modelData.name, left)

    Row {
        id: row
        height: parent.height
        spacing: 4                        // closer than the bars' gaps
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
