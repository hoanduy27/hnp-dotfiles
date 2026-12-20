import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs
import qs.modules
import qs.services

// Details view of the media pill, in the bar's colours (teal #005550, white text,
// accent #7AE2CF) and 85 % opaque like every picom window.
Rectangle {
    id: root
    property var player: null
    readonly property real pad: 14
    readonly property real artSize: 200

    width: artSize + pad * 2
    height: col.implicitHeight + pad * 2
    radius: 12
    color: Theme.background
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.12)
    opacity: 0.85

    component Glyph: Text {
        property bool active: true
        property bool usable: true
        signal clicked
        font.family: Theme.iconFont
        color: !usable ? Qt.rgba(1, 1, 1, 0.3) : active ? Theme.white : Qt.rgba(1, 1, 1, 0.55)
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            enabled: parent.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    Text {
        visible: root.player === null
        anchors.centerIn: parent
        text: "No media player running"
        color: Theme.white
        font.family: Theme.font
        font.pointSize: 10
    }

    Column {
        id: col
        visible: root.player !== null
        x: root.pad; y: root.pad
        width: root.artSize
        spacing: 8

        // player name
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16
                sourceSize: Qt.size(32, 32)
                source: Player.appIcon()
                visible: source != ""
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.player ? root.player.identity : ""
                color: Theme.white
                font.family: Theme.font
                font.pointSize: 10
            }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.15) }

        // cover: jumps to the player
        Rectangle {
            width: root.artSize; height: root.artSize
            radius: 6
            color: Qt.rgba(0, 0, 0, 0.25)
            clip: true
            Text {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                text: "󰝚"
                color: Qt.rgba(1, 1, 1, 0.4)
                font.family: Theme.iconFont
                font.pointSize: 48
            }
            Image {
                id: art
                anchors.fill: parent
                source: root.player ? root.player.trackArtUrl : ""
                sourceSize: Qt.size(root.artSize * 2, root.artSize * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { Player.raise(); Popups.media = false; }
            }
        }

        // title (jumps to the player) and artist
        Column {
            width: parent.width
            spacing: 1
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: Player.title
                color: Theme.white
                font.family: Theme.font
                font.pointSize: 13
                font.bold: true
                MouseArea {
                    anchors.centerIn: parent
                    width: Math.min(parent.implicitWidth, parent.width); height: parent.height
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Player.raise(); Popups.media = false; }
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: Player.artist
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: 10
            }
        }

        // position, length and the seek bar
        Item {
            id: seekBox
            width: parent.width
            height: 30
            readonly property real length: root.player && root.player.lengthSupported ? root.player.length : 0
            readonly property bool seekable: root.player !== null && root.player.canSeek && length > 0
            property real dragPos: -1
            readonly property real pos: dragPos >= 0 ? dragPos : (root.player ? root.player.position : 0)
            readonly property real frac: length > 0 ? Math.max(0, Math.min(1, pos / length)) : 0

            Text {
                anchors.left: parent.left
                text: Player.fmt(seekBox.pos)
                color: Theme.white; font.family: Theme.font; font.pointSize: 9
            }
            Text {
                anchors.right: parent.right
                text: seekBox.length > 0 ? Player.fmt(seekBox.length) : "--:--"
                color: Theme.white; font.family: Theme.font; font.pointSize: 9
            }
            Rectangle {
                id: track
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                width: parent.width; height: 4; radius: 2
                color: Qt.rgba(1, 1, 1, 0.2)
                Rectangle { width: track.width * seekBox.frac; height: parent.height; radius: 2; color: Theme.accent }
                Rectangle {
                    visible: seekBox.length > 0
                    x: track.width * seekBox.frac - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12; height: 12; radius: 6
                    color: Theme.white
                }
            }
            MouseArea {
                anchors.left: parent.left; anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 16
                enabled: seekBox.seekable
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                function at(mx) { return Math.max(0, Math.min(1, mx / width)) * seekBox.length; }
                onPressed: (m) => seekBox.dragPos = at(m.x)
                onPositionChanged: (m) => { if (pressed) seekBox.dragPos = at(m.x); }
                onReleased: (m) => {
                    if (root.player && root.player.positionSupported) root.player.position = at(m.x);
                    seekBox.dragPos = -1;
                }
                onCanceled: seekBox.dragPos = -1
            }
        }

        // loop | previous play next | shuffle
        Item {
            width: parent.width
            height: 26
            Glyph {
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                usable: root.player !== null && root.player.loopSupported
                active: usable && root.player.loopState !== MprisLoopState.None
                text: !usable ? "󰑗" : root.player.loopState === MprisLoopState.Track ? "󰑘"
                    : root.player.loopState === MprisLoopState.Playlist ? "󰑖" : "󰑗"
                font.pointSize: 13
                onClicked: root.player.loopState =
                    root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                  : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track
                  : MprisLoopState.None
            }
            Row {
                anchors.centerIn: parent
                spacing: 18
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    usable: root.player !== null && root.player.canGoPrevious
                    text: "󰒮"; font.pointSize: 14
                    onClicked: root.player.previous()
                }
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    usable: root.player !== null && root.player.canTogglePlaying
                    text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"; font.pointSize: 18
                    onClicked: root.player.togglePlaying()
                }
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    usable: root.player !== null && root.player.canGoNext
                    text: "󰒭"; font.pointSize: 14
                    onClicked: root.player.next()
                }
            }
            Glyph {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                usable: root.player !== null && root.player.shuffleSupported
                active: usable && root.player.shuffle
                text: active ? "󰒝" : "󰒞"
                font.pointSize: 13
                onClicked: root.player.shuffle = !root.player.shuffle
            }
        }

        // equalizer
        Equalizer {
            anchors.horizontalCenter: parent.horizontalCenter
            barWidth: 12
            spacing: 6
            maxHeight: 30
            radius: 2
        }
    }
}
