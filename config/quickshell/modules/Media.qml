import QtQuick
import Quickshell
import qs
import qs.services

// cava and nowplaying: left play/pause, middle media popup, right next
Module {
    id: root
    property real size: 9
    property string text: ""
    property bool clicks: true        // config_vertical: cava has no click actions
    property bool popupClick: true    // config_vertical: nowplaying has no middle click
    color: Theme.ignore
    leftAction: !clicks ? null : () => Quickshell.execDetached(["playerctl", "play-pause"])
    middleAction: !(clicks && popupClick) ? null : () => Popups.toggleMedia(Popups.focusedScreen())
    rightAction: !clicks ? null : () => Quickshell.execDetached(["playerctl", "next"])
    PolybarText { size: root.size; text: root.text }
}
