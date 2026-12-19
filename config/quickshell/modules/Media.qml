import QtQuick
import Quickshell
import qs
import qs.services

// cava and nowplaying: left play/pause, middle media popup, right next
Module {
    id: root
    property real size: 9
    property string text: ""
    color: Theme.ignore
    leftAction: () => Quickshell.execDetached(["playerctl", "play-pause"])
    middleAction: () => Popups.media = !Popups.media
    rightAction: () => Quickshell.execDetached(["playerctl", "next"])
    PolybarText { size: root.size; text: root.text }
}
