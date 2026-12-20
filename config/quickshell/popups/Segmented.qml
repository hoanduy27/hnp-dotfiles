import QtQuick
import qs

// A row of choices, one selected (power mode, charge limit).
// model: [{ value, label }]; `picked(value)` on click.
Rectangle {
    id: root
    property var model: []
    property var selected: null
    signal picked(var value)
    width: parent ? parent.width : 296
    height: 28
    radius: 8
    color: Qt.rgba(1, 1, 1, 0.08)
    opacity: enabled ? 1 : 0.45
    Row {
        anchors { fill: parent; margins: 2 }
        Repeater {
            model: root.model
            Rectangle {
                required property var modelData
                readonly property bool on: root.selected === modelData.value
                width: (root.width - 4) / root.model.length
                height: parent.height
                radius: 6
                color: on ? Theme.accent : mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: modelData.label
                    color: on ? "#10221f" : Theme.white
                    font.family: Theme.fontList; font.pointSize: 9; font.bold: on
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(modelData.value) }
            }
        }
    }
}
