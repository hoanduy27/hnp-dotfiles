import QtQuick
import qs
import qs.services

Module {
    id: root
    property real size: 9
    color: Theme.background
    leftAction: () => Theme.popupTerm(["bluetui"])
    rightAction: () => Feeds.run("bluetooth.sh", ["--next"])
    PolybarText { size: root.size; text: Feeds.bluetooth }
}
