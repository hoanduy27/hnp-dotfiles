import QtQuick
import qs

// configure / reload / wallpaper buttons (custom/script, padding 2)
Module {
    id: root
    property real size: 9
    property string icon: ""
    property color fg: Theme.white
    color: Theme.background
    padding: 2
    BarText { size: root.size; label: root.icon; color: root.fg }
}
