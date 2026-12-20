import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs

// Bluetooth card (bar bluetooth module): power switch, scan, the paired devices
// (click = connect / disconnect) and, while scanning, new ones (click = pair + connect).
// bluetui stays one click away at the bottom.
Column {
    id: root
    property bool shown: false              // the card is open: scan only then
    signal openTui
    width: 296
    spacing: 6

    // two controllers here (built-in + dongle): use the one that is on, so the card isn't
    // "off" while the other works; with none on, Quickshell's default
    readonly property var adapter: Bluetooth.adapters.values.find(a => a.enabled) ?? Bluetooth.defaultAdapter
    readonly property bool on: adapter !== null && adapter.enabled
    readonly property var all: Bluetooth.devices.values
    readonly property var known: all.filter(d => d.paired || d.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var found: all.filter(d => !d.paired && !d.connected && d.deviceName !== "")

    // stop scanning when the card closes
    // lazy, like the wifi card: header first, device rows right after, dropped on close
    property bool ready: false
    onShownChanged: {
        ready = false;
        if (shown) fill.restart();
        else if (adapter && adapter.discovering) adapter.discovering = false;
    }
    Timer { id: fill; interval: 16; onTriggered: root.ready = true }

    function glyph(icon: string): string {
        if (/headset|headphone/.test(icon)) return "󰋋";
        if (/audio|speaker/.test(icon)) return "󰓃";
        if (/mouse/.test(icon)) return "󰍽";
        if (/keyboard/.test(icon)) return "󰌌";
        if (/phone/.test(icon)) return "󰏲";
        if (/computer/.test(icon)) return "󰇄";
        if (/gaming|joystick/.test(icon)) return "󰊴";
        return "󰂯";
    }
    function stateText(d: var): string {
        if (d.pairing) return "Pairing…";
        switch (d.state) {
        case BluetoothDeviceState.Connecting: return "Connecting…";
        case BluetoothDeviceState.Disconnecting: return "Disconnecting…";
        case BluetoothDeviceState.Connected: return "Connected";
        }
        return d.paired ? "Paired" : "";
    }
    function act(d: var): void {
        if (d.connected) d.disconnect();
        else if (d.paired) d.connect();
        else { root.pairing = d; d.trusted = true; d.pair(); }
    }
    property var pairing: null           // connect it once paired
    Connections {
        target: root.pairing
        function onPairedChanged(): void { if (root.pairing && root.pairing.paired) { root.pairing.connect(); root.pairing = null; } }
    }

    CardHeader {
        icon: root.on ? "󰂯" : "󰂲"
        title: "Bluetooth"
        checked: root.on
        action: "󰑓"
        actionActive: root.adapter !== null && root.adapter.discovering
        // every controller at once: toggling only one could switch off the built-in one and
        // then switch on the dongle, which the paired devices don't know
        onToggled: { const on = !root.on; for (const a of Bluetooth.adapters.values) a.enabled = on; }
        onActionClicked: if (root.adapter) root.adapter.discovering = !root.adapter.discovering
    }

    Text {
        visible: root.adapter === null || !root.on
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 10; bottomPadding: 10
        text: root.adapter === null ? "No Bluetooth adapter" : "Bluetooth is off"
        color: Qt.rgba(1, 1, 1, 0.6)
        font.family: Theme.fontList
        font.pointSize: 9
    }

    Repeater {
        model: root.ready && root.on ? root.known : []
        CardRow {
            required property var modelData
            icon: root.glyph(modelData.icon)
            title: modelData.name || modelData.address
            subtitle: root.stateText(modelData)
            trailing: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : ""
            active: modelData.connected
            busy: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting
                  || modelData.state === BluetoothDeviceState.Disconnecting
            onClicked: root.act(modelData)
        }
    }

    // new devices, while scanning
    Text {
        visible: root.on && root.adapter.discovering
        text: root.found.length ? "Available" : "Searching…"
        color: Qt.rgba(1, 1, 1, 0.6)
        font.family: Theme.fontList
        font.pointSize: 8
        leftPadding: 10; topPadding: 4
    }
    Repeater {
        model: root.ready && root.on && root.adapter.discovering ? root.found : []
        CardRow {
            required property var modelData
            icon: root.glyph(modelData.icon)
            title: modelData.deviceName
            subtitle: modelData.pairing ? "Pairing…" : modelData.address
            busy: modelData.pairing
            onClicked: root.act(modelData)
        }
    }

    CardFooter { label: "Open bluetui"; onClicked: root.openTui() }
}
