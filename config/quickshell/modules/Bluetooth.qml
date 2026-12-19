import QtQuick
import Quickshell
import qs
import qs.services

Module {
    id: root
    property real size: 9
    property bool vertical: false   // config_vertical: click toggles power, right-click settings
    color: Theme.background
    leftAction: () => vertical ? Feeds.run("bluetooth.sh", ["--toggle"]) : Theme.popupTerm(["bluetui"])
    rightAction: () => vertical ? Quickshell.execDetached(["gnome-control-center", "bluetooth"]) : Feeds.run("bluetooth.sh", ["--next"])
    PolybarText { size: root.size; text: Feeds.bluetooth }
}
