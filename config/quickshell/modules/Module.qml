import QtQuick
import qs

// One polybar module: a coloured block with padding, click and scroll
// actions. Width changes animate; clickable blocks get a hover highlight.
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

    Behavior on implicitWidth { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 200 } }

    Rectangle {
        anchors.fill: parent
        color: Theme.white
        opacity: mouse.containsMouse && root.clickable ? 0.14 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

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
