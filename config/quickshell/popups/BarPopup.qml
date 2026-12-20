import QtQuick
import Quickshell
import qs

// A card that opens from a bar module (bluetooth, wifi): an xdg popup anchored to the
// module, so Hyprland places it next to it and closes it on a click outside (grabFocus
// also gives it the keyboard, for the wifi password).
PopupWindow {
    id: root
    required property Item target       // the bar module
    property bool above: false          // bottom bar: open upwards
    property bool open: false
    default property alias content: frame.data
    readonly property real pad: 12
    property real cardWidth: 320

    anchor.item: target
    anchor.edges: above ? Edges.Top : Edges.Bottom
    anchor.gravity: above ? Edges.Top : Edges.Bottom
    anchor.margins.top: above ? 0 : 6
    anchor.margins.bottom: above ? 6 : 0
    anchor.adjustment: PopupAdjustment.All
    grabFocus: true
    visible: open
    color: "transparent"
    implicitWidth: frame.width
    implicitHeight: frame.height
    // the compositor dismissed it (click outside): keep `open` in step
    onVisibleChanged: if (!visible) open = false

    Rectangle {
        id: frame
        width: root.cardWidth
        height: childrenRect.height + root.pad * 2
        radius: 12
        color: Theme.background
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        opacity: 0.92
        focus: true
        Keys.onEscapePressed: root.open = false
    }
}
