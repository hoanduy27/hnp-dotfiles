import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs
import qs.popups
import qs.services

// Bluetooth status, live from BlueZ (Quickshell.Bluetooth: updates as devices connect /
// disconnect and the adapter turns on / off; bluetooth.sh's watcher only redrew on
// right-click). Same text as bluetooth.sh:
//   "󰂱 <alias> (<battery>%) (i/n)"   connected; right-click cycles through them
//   "󰂯 no device"                     on, nothing connected
//   "󰂲 off"                           adapter powered off
//   "󰂲 N/A"                           no adapter / bluetooth service
Module {
    id: root
    property real size: 9
    property bool vertical: false   // config_vertical: click toggles power, right-click settings
    property bool popupAbove: true  // the card opens upwards (bottom bar) or downwards (top)
    color: Theme.background
    padding: 2                      // same as wifi / volume (the pill needs room at its ends)

    // this machine has two controllers (built-in + dongle) and Quickshell's default can be
    // the one that is off: like bluetooth.sh, it's on when any controller is on
    readonly property var adapters: Bluetooth.adapters.values
    readonly property bool anyOn: adapters.some(a => a.enabled)
    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)
        .sort((a, b) => a.address.localeCompare(b.address))
    property int index: 0           // which connected device is shown (right-click: next)
    readonly property var shown: connected.length ? connected[index % connected.length] : null

    // bluetooth.sh's maxlen 20: longer aliases keep 2/3 from the start and 1/3 from the end
    function alias(d: var): string {
        const n = d.name || d.deviceName || d.address, max = 20;
        return n.length > max ? n.slice(0, Math.floor(max * 2 / 3)) + "..." + n.slice(-Math.floor(max / 3)) : n;
    }
    readonly property string label: {
        if (!adapters.length) return "󰂲 N/A";
        if (!anyOn) return "󰂲%{F#707880} off";              // grey, like wifi's "disconnected"
        if (!shown) return "󰂯 %{I+}no device%{I-}";
        let s = "󰂱 " + alias(shown);
        if (shown.batteryAvailable) s += " (" + Math.round(shown.battery * 100) + "%)";
        if (connected.length > 1) s += " (" + (index % connected.length + 1) + "/" + connected.length + ")";
        return s;
    }

    // click = the bluetooth card (popups/BluetoothCard.qml), middle-click = bluetui
    leftAction: () => vertical ? Feeds.run("bluetooth.sh", ["--toggle"]) : card.open = !card.open
    middleAction: vertical ? null : () => Theme.popupTerm(["bluetui"])
    rightAction: () => vertical ? Quickshell.execDetached(["gnome-control-center", "bluetooth"])
                                : root.index = (root.index + 1) % Math.max(1, root.connected.length)
    PolybarText { size: root.size; text: root.label }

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
