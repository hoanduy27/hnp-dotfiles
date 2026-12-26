import QtQuick
import qs

// One line of text that slides when it doesn't fit (the media card's title and artist):
// centred and still when it fits; otherwise it waits, then scrolls left at a steady speed
// with a second copy following, so it loops without a jump. Only animates while visible.
Item {
    id: root
    property string text: ""
    property color color: Theme.white
    property string family: Theme.font
    property real pointSize: 10
    property bool bold: false
    property bool clickable: false
    property real speed: 40              // px per second
    property real gap: 40                // between the end and the next copy
    signal clicked

    width: parent ? parent.width : 200
    height: first.implicitHeight
    clip: true
    readonly property bool overflows: first.implicitWidth > width

    component Line: Text {
        text: root.text
        color: root.color
        font.family: root.family
        font.pointSize: root.pointSize
        font.bold: root.bold
    }
    Row {
        id: strip
        x: root.overflows ? 0 : Math.round((root.width - first.implicitWidth) / 2)
        spacing: root.gap
        Line { id: first }
        Line { visible: root.overflows }
    }
    SequentialAnimation {
        id: slide
        running: root.overflows && root.visible
        loops: Animation.Infinite
        PauseAnimation { duration: 1500 }
        NumberAnimation {
            target: strip; property: "x"
            from: 0; to: -(first.implicitWidth + root.gap)
            duration: (first.implicitWidth + root.gap) / root.speed * 1000
        }
        onStopped: strip.x = Qt.binding(() => root.overflows ? 0 : Math.round((root.width - first.implicitWidth) / 2))
    }
    // a new track starts from its beginning
    onTextChanged: if (slide.running) slide.restart()

    MouseArea {
        visible: root.clickable
        anchors.centerIn: parent
        width: Math.min(first.implicitWidth, root.width); height: parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
