import QtQuick
import qs

// Volume line of the sound card: mute button · track over 0..150 % · value.
// Like the bar's volume pill: teal up to 100 %, orange past it, a tick at 100 %.
// `level` (0..1, live peak) is drawn as a thin line under the track, as pavucontrol does.
Item {
    id: root
    property real value: 0                // 1 = 100 %
    property bool muted: false
    property real level: -1               // < 0: no meter
    readonly property real max: 1.5       // pavucontrol's slider end
    signal moved(real v)
    signal muteClicked
    width: parent ? parent.width : 296
    height: 26

    Text {
        id: mute
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
        width: 20
        text: root.muted ? "󰝟" : root.value < 0.34 ? "󰕿" : root.value < 0.67 ? "󰖀" : "󰕾"
        color: root.muted ? Theme.disabled : muteMouse.containsMouse ? Theme.accent : Theme.white
        font.family: Theme.iconFont; font.pointSize: 12
        MouseArea { id: muteMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.muteClicked() }
    }
    Item {
        id: track
        anchors { left: mute.right; leftMargin: 8; right: val.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        height: 18
        readonly property real pos: Math.max(0, Math.min(1, root.value / root.max))
        readonly property real hundred: 1 / root.max
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.18) }
        Rectangle {     // past 100 %
            visible: track.pos > track.hundred
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width * track.hundred - 3; width: parent.width * (track.pos - track.hundred) + 3
            height: 6; radius: 3
            color: root.muted ? Theme.disabled : "#d9822b"
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(6, parent.width * Math.min(track.pos, track.hundred)); height: 6; radius: 3
            color: root.muted ? Theme.disabled : Theme.accent
        }
        Rectangle {     // the 100 % mark
            x: parent.width * track.hundred - 1; anchors.verticalCenter: parent.verticalCenter
            width: 2; height: 10; radius: 1; color: Qt.rgba(1, 1, 1, 0.45)
        }
        Rectangle {     // live level
            visible: root.level >= 0
            anchors { bottom: parent.bottom; bottomMargin: -1 }
            width: parent.width * Math.min(1, root.level); height: 2; radius: 1
            color: Qt.rgba(1, 1, 1, root.muted ? 0.2 : 0.55)
        }
        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, parent.width * track.pos - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: 7; color: Theme.white
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            // snap to 100 % within 2 %, so it is easy to land on
            function set(x: real): void {
                let v = Math.max(0, Math.min(1, (x - 4) / track.width)) * root.max;
                if (Math.abs(v - 1) < 0.02) v = 1;
                root.moved(v);
            }
            onPressed: (ev) => set(ev.x)
            onPositionChanged: (ev) => { if (pressed) set(ev.x); }
            onWheel: (ev) => root.moved(Math.max(0, Math.min(root.max, Math.round((root.value + (ev.angleDelta.y > 0 ? 0.02 : -0.02)) * 50) / 50)))
        }
    }
    Text {
        id: val
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: Math.max(38, implicitWidth)
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100) + "%"
        color: root.value > 1.001 && !root.muted ? "#d9822b" : Qt.rgba(1, 1, 1, 0.75)
        font.family: Theme.fontList; font.pointSize: 9
    }
}
