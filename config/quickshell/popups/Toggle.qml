import QtQuick
import qs

// on/off switch of the bluetooth / wifi cards
Rectangle {
    id: root
    property bool checked: false
    signal toggled
    width: 38; height: 20; radius: 10
    color: checked ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
    Behavior on color { ColorAnimation { duration: 120 } }
    Rectangle {
        width: 16; height: 16; radius: 8
        y: 2; x: root.checked ? root.width - width - 2 : 2
        color: Theme.white
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
