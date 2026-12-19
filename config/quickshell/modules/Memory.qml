import QtQuick
import qs
import qs.services

Module {
    id: root
    property real size: 10
    color: Theme.background
    padding: 1
    leftAction: () => Theme.popupTerm(["htop"])
    BarText { size: root.size; color: Theme.primary; text: "   " }
    BarText { size: root.size; text: Sys.memMB + " MiB" }
}
