import QtQuick
import qs

// one device / network line of the bluetooth / wifi cards:
//   icon | title + subtitle | trailing text (e.g. battery, lock)
Rectangle {
    id: root
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string trailing: ""
    property bool active: false           // connected: accent icon, bold title
    property bool busy: false             // connecting / pairing: pulsing
    signal clicked
    width: parent ? parent.width : 296
    height: 44
    radius: 8
    color: mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : active ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
    opacity: busy ? pulse.value : 1
    QtObject { id: pulse; property real value: 1 }
    SequentialAnimation {
        running: root.busy; loops: Animation.Infinite
        NumberAnimation { target: pulse; property: "value"; to: 0.45; duration: 500 }
        NumberAnimation { target: pulse; property: "value"; to: 1; duration: 500 }
        onStopped: pulse.value = 1
    }
    Text {
        id: ic
        x: 10; anchors.verticalCenter: parent.verticalCenter
        width: 22
        horizontalAlignment: Text.AlignHCenter
        text: root.icon
        color: root.active ? Theme.accent : Theme.white
        font.family: Theme.iconFont
        font.pointSize: 13
    }
    Column {
        anchors { left: ic.right; leftMargin: 10; right: tr.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 1
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.title
            color: Theme.white
            font.family: Theme.fontList
            font.pointSize: 10
            font.bold: root.active
        }
        Text {
            visible: text !== ""
            width: parent.width
            elide: Text.ElideRight
            text: root.subtitle
            color: Qt.rgba(1, 1, 1, 0.6)
            font.family: Theme.fontList
            font.pointSize: 8
        }
    }
    Text {
        id: tr
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: root.trailing
        color: Qt.rgba(1, 1, 1, 0.7)
        font.family: Theme.fontList
        font.pointSize: 9
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
