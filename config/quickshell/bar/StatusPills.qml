import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules
import qs.services

// wifi · bluetooth as separate pills, centred at the top of the screen (MediaPill.qml
// creates it per monitor; volume sits next to the media pill at the bottom). On a narrow
// screen (services/BarLayout.qml) they sit at the bottom instead, at bottomLeft, left of
// volume + media, and their cards open upwards.
PanelWindow {
    id: bar
    required property var modelData
    property bool compact: false
    property real bottomLeft: 0
    screen: modelData
    color: "transparent"
    anchors { top: !compact; bottom: compact; left: true }
    margins { top: 1; bottom: 1
              left: compact ? bottomLeft : Math.round(modelData.width / 2 - bar.implicitWidth / 2) }
    // the widest the pills have been: wifi's speeds change width every second, and a
    // centred group would wobble with them (pills centred inside)
    property real holdWidth: 0
    readonly property real rowWidth: row.implicitWidth
    onRowWidthChanged: if (rowWidth > holdWidth) holdWidth = Math.ceil(rowWidth)
    readonly property real pillsWidth: Math.max(holdWidth, row.implicitWidth)
    implicitWidth: pillsWidth
    onPillsWidthChanged: BarLayout.setPills(modelData.name, pillsWidth)
    Component.onCompleted: BarLayout.setPills(modelData.name, pillsWidth)
    implicitHeight: 18
    exclusionMode: ExclusionMode.Ignore   // hdbar-left already reserves the top edge
    WlrLayershell.namespace: "hnp-bar"
    mask: Region { item: row }

    // the pills pass scrolls on (Module.qml): previous / next desktop, as on the bar
    BarArea { clicks: false }

    Row {
        id: row
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: 6
        Item {
            width: wlan.implicitWidth; height: 18
            Rounded { Wlan { id: wlan; popupAbove: bar.compact } }
        }
        Item {
            width: bt.implicitWidth; height: 18
            Rounded { Bluetooth { id: bt; size: 10; popupAbove: bar.compact } }
        }
    }
}
