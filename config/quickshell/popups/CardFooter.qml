import QtQuick
import qs

// "Open <tui>" link at the bottom of the bluetooth / wifi cards
Item {
    id: root
    property string label: ""
    signal clicked
    width: parent ? parent.width : 296
    height: 26
    Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.15) }
    Text {
        anchors { right: parent.right; rightMargin: 4; bottom: parent.bottom }
        text: root.label + "  󰁔"
        color: mouse.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.7)
        font.family: Theme.fontList
        font.pointSize: 9
        MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
    }
}
