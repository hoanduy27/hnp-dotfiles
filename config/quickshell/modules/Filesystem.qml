import QtQuick
import Quickshell
import qs
import qs.services

Module {
    id: root
    property real size: 10
    color: Theme.background
    leftAction: () => Quickshell.execDetached(["nautilus"])
    BarText { size: root.size; label: "\uf0c7 " + Sys.fsPct + "% " }
}
