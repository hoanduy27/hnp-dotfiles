import QtQuick
import qs

// title line of the bluetooth / wifi cards: icon + title, an optional action glyph
// (rescan), and the on/off switch
Item {
    id: root
    property string icon: ""
    property string title: ""
    property bool checked: false
    property bool showSwitch: true        // false: a plain section title
    property string note: ""             // small text right of the title
    property string action: ""            // glyph of an extra button left of the switch
    property bool actionActive: false     // e.g. scanning: spins
    signal toggled
    signal actionClicked
    width: parent ? parent.width : 296
    height: 28
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Text { text: root.icon; color: Theme.white; font.family: Theme.iconFont; font.pointSize: 13; anchors.verticalCenter: parent.verticalCenter }
        Text { text: root.title; color: Theme.white; font.family: Theme.fontList; font.pointSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
        Text { visible: root.note !== ""; text: root.note; color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 9; anchors.verticalCenter: parent.verticalCenter }
    }
    Text {
        id: act
        visible: root.action !== "" && root.checked
        anchors { right: sw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: root.action
        color: root.actionActive ? Theme.accent : Theme.white
        font.family: Theme.iconFont
        font.pointSize: 12
        RotationAnimation on rotation { running: root.actionActive; loops: Animation.Infinite; from: 0; to: 360; duration: 1200 }
        onVisibleChanged: rotation = 0
        MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: root.actionClicked() }
    }
    Toggle {
        id: sw
        visible: root.showSwitch
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        checked: root.checked
        onToggled: root.toggled()
    }
}
