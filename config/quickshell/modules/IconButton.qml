import QtQuick
import qs

// bar icon buttons (custom/script, padding 2): the settings button
Module {
    id: root
    property real size: 9
    property string icon: ""
    property color fg: Theme.white
    color: Theme.background
    padding: 2
    BarText { size: root.size; label: root.icon; color: root.fg }
}
