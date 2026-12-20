import QtQuick
import Quickshell
import qs
import qs.popups
import qs.services

Module {
    id: root
    property real size: 9
    property bool vertical: false   // config_vertical: click toggles power, right-click settings
    property bool popupAbove: true  // the card opens upwards (bottom bar) or downwards (top)
    color: Theme.background
    // click = the bluetooth card (popups/BluetoothCard.qml), middle-click = bluetui
    leftAction: () => vertical ? Feeds.run("bluetooth.sh", ["--toggle"]) : card.open = !card.open
    middleAction: vertical ? null : () => Theme.popupTerm(["bluetui"])
    rightAction: () => vertical ? Quickshell.execDetached(["gnome-control-center", "bluetooth"]) : Feeds.run("bluetooth.sh", ["--next"])
    PolybarText { size: root.size; text: Feeds.bluetooth }

    BarPopup {
        id: card
        target: root
        above: root.popupAbove
        BluetoothCard {
            x: card.pad; y: card.pad
            shown: card.open
            onOpenTui: { card.open = false; Theme.popupTerm(["bluetui"]); }
        }
    }
}
