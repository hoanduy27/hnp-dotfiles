import QtQuick
import Quickshell
import qs

Module {
    id: root
    property real size: 10
    color: Theme.white
    padding: 2
    leftAction: () => Quickshell.execDetached([Theme.scripts + "/popup-powermenu.sh", "--popup"])
    BarText { size: root.size; color: Theme.success; label: "⏻" }
}
