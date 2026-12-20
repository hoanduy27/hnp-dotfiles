import QtQuick
import qs

// One polybar module: a coloured block with padding, click and scroll
// actions. Like polybar it redraws at once: no width/colour tweens, no hover highlight.
Rectangle {
    id: root

    property real padding: 0
    property bool clickable: leftAction !== null || middleAction !== null || rightAction !== null
    property var leftAction: null
    property var middleAction: null
    property var rightAction: null
    property var scrollUpAction: null
    property var scrollDownAction: null
    default property alias content: row.data

    color: "transparent"
    height: parent ? parent.height : 18
    implicitWidth: row.implicitWidth + padding * Theme.padUnit * 2
    width: implicitWidth
    clip: true

    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        // only the buttons this module has actions for: polybar hands any other click
        // to the bar's own click-left/right (show-apps.sh, alacritty)
        acceptedButtons: (root.leftAction !== null ? Qt.LeftButton : 0)
                       | (root.middleAction !== null ? Qt.MiddleButton : 0)
                       | (root.rightAction !== null ? Qt.RightButton : 0)
        onClicked: (ev) => {
            const f = ev.button === Qt.LeftButton ? root.leftAction
                    : ev.button === Qt.MiddleButton ? root.middleAction : root.rightAction;
            if (f) f();
        }
        onWheel: (ev) => {
            const f = ev.angleDelta.y > 0 ? root.scrollUpAction : root.scrollDownAction;
            if (f) f(); else ev.accepted = false;
        }
    }
}
