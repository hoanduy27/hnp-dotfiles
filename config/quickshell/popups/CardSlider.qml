import QtQuick
import qs

// icon · track · value, for the cards (brightness, blue light strength). Drag, click or
// scroll; `moved(v)` with v in 0..1.
Item {
    id: root
    property string icon: ""
    property real value: 0
    property string valueText: Math.round(value * 100) + "%"
    signal moved(real v)
    signal released                       // the drag (or click) ended
    width: parent ? parent.width : 296
    height: 30
    opacity: enabled ? 1 : 0.4

    Text {
        id: ic
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
        width: 20
        text: root.icon; color: Theme.white
        font.family: Theme.iconFont; font.pointSize: 12
    }
    Item {
        id: track
        anchors { left: ic.right; leftMargin: 8; right: val.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        height: 18
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.18) }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(6, parent.width * root.value); height: 6; radius: 3; color: Theme.accent }
        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, parent.width * root.value - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: 7; color: Theme.white
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            function set(x: real): void { root.moved(Math.max(0, Math.min(1, (x - 4) / track.width))); }
            onPressed: (ev) => set(ev.x)
            onPositionChanged: (ev) => { if (pressed) set(ev.x); }
            onReleased: root.released()
            onWheel: (ev) => root.moved(Math.max(0, Math.min(1, root.value + (ev.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }
    Text {
        id: val
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: Math.max(38, implicitWidth)
        horizontalAlignment: Text.AlignRight
        text: root.valueText; color: Qt.rgba(1, 1, 1, 0.75)
        font.family: Theme.fontList; font.pointSize: 9
    }
}
