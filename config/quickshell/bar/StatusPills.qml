import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules

// wifi · bluetooth as separate pills, centred at the top of the screen (MediaPill.qml
// creates it per monitor; volume sits next to the media pill at the bottom).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    color: "transparent"
    anchors { top: true; left: true }
    margins { top: 1; left: Math.round(modelData.width / 2 - bar.implicitWidth / 2) }
    // the widest the pills have been: wifi's speeds change width every second, and a
    // centred group would wobble with them (pills centred inside)
    property real holdWidth: 0
    readonly property real rowWidth: row.implicitWidth
    onRowWidthChanged: if (rowWidth > holdWidth) holdWidth = Math.ceil(rowWidth)
    implicitWidth: Math.max(holdWidth, row.implicitWidth)
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"
    mask: Region { item: row }

    Row {
        id: row
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: 6
        Item {
            width: wlan.implicitWidth; height: 18
            Rounded { Wlan { id: wlan } }
        }
        Item {
            width: bt.implicitWidth; height: 18
            Rounded { Bluetooth { id: bt; size: 10; popupAbove: false } }
        }
    }
}
