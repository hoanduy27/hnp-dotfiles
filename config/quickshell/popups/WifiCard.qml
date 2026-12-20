import QtQuick
import Quickshell
import Quickshell.Networking
import qs

// Wi-Fi card (bar wifi module): power switch, rescan, the networks around (connected
// first, then saved, then by signal). Click: connected = disconnect, saved or open =
// connect, secured = asks for the password inline. nmtui stays one click away.
Column {
    id: root
    property bool shown: false
    signal openTui
    width: 296
    spacing: 6

    readonly property var dev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool on: Networking.wifiEnabled
    // one entry per name (the strongest access point), best first
    readonly property var nets: {
        if (!dev) return [];
        const seen = {};
        for (const n of dev.networks.values) {
            if (!n.name) continue;
            if (!seen[n.name] || root.strength(n) > root.strength(seen[n.name])) seen[n.name] = n;
        }
        return Object.values(seen).sort((a, b) =>
            (b.connected - a.connected) || (b.known - a.known) || (root.strength(b) - root.strength(a)));
    }
    // scan while the card is open
    Binding { when: root.dev !== null; target: root.dev; property: "scannerEnabled"; value: root.shown && root.on }

    property var asking: null          // network waiting for its password
    property string error: ""
    // lazy: the card appears at once with its header, the network rows are built just
    // after (building them all in the opening frame held the card back), and dropped
    // again when it closes
    property bool ready: false
    onShownChanged: { asking = null; error = ""; ready = false; if (shown) fill.restart(); }
    Timer { id: fill; interval: 16; onTriggered: root.ready = true }

    function strength(n: var): real { const s = n.signalStrength; return s > 1 ? s / 100 : s; }
    function glyph(n: var): string { return ["󰤟", "󰤢", "󰤥", "󰤨"][Math.min(3, Math.floor(root.strength(n) * 4))]; }
    function secured(n: var): bool { return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Unknown; }
    function stateText(n: var): string {
        switch (n.state) {
        case ConnectionState.Connecting: return "Connecting…";
        case ConnectionState.Disconnecting: return "Disconnecting…";
        case ConnectionState.Connected: return "Connected";
        }
        return n.known ? "Saved" : "";
    }
    function act(n: var): void {
        root.error = "";
        if (n.connected) n.disconnect();
        else if (n.known || !root.secured(n)) n.connect();
        else { root.asking = n; }
    }

    CardHeader {
        icon: root.on ? "󰤨" : "󰤮"
        title: "Wi-Fi"
        checked: root.on
        action: "󰑓"
        actionActive: root.dev !== null && root.dev.scannerEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        onActionClicked: if (root.dev) { root.dev.scannerEnabled = false; root.dev.scannerEnabled = true; }
    }

    Text {
        visible: root.on && root.dev !== null && (!root.ready || root.nets.length === 0)
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 10; bottomPadding: 10
        text: root.ready ? "Scanning…" : "Loading…"
        color: Qt.rgba(1, 1, 1, 0.6)
        font.family: Theme.fontList
        font.pointSize: 9
    }

    Text {
        visible: !root.on || root.dev === null
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 10; bottomPadding: 10
        text: root.dev === null ? "No Wi-Fi device" : "Wi-Fi is off"
        color: Qt.rgba(1, 1, 1, 0.6)
        font.family: Theme.fontList
        font.pointSize: 9
    }

    // the list scrolls past 7 networks
    Flickable {
        visible: root.ready && root.on && root.dev !== null
        width: parent.width
        height: Math.min(list.implicitHeight, 7 * 46)
        contentHeight: list.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: list
            width: parent.width
            spacing: 2
            Repeater {
                model: root.ready && root.on ? root.nets : []
                Column {
                    id: item
                    required property var modelData
                    width: list.width
                    spacing: 4
                    Connections {
                        target: item.modelData
                        function onConnectionFailed(reason: var): void {
                            root.error = reason === ConnectionFailReason.NoSecrets ? "Wrong or missing password" : "Could not connect";
                            if (!item.modelData.known && root.secured(item.modelData)) root.asking = item.modelData;
                        }
                    }
                    CardRow {
                        icon: root.glyph(item.modelData)
                        title: item.modelData.name
                        subtitle: root.stateText(item.modelData)
                        trailing: root.secured(item.modelData) ? "󰌾" : ""
                        active: item.modelData.connected
                        busy: item.modelData.stateChanging
                        onClicked: root.act(item.modelData)
                    }
                    // password, inline under the network
                    Row {
                        visible: root.asking === item.modelData
                        x: 10
                        spacing: 6
                        onVisibleChanged: if (visible) { pw.text = ""; pw.forceActiveFocus(); }
                        Rectangle {
                            width: list.width - 90; height: 28; radius: 6
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.width: pw.activeFocus ? 1 : 0
                            border.color: Theme.accent
                            TextInput {
                                id: pw
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                color: Theme.white
                                font.family: Theme.fontList
                                font.pointSize: 10
                                clip: true
                                onAccepted: go.clicked()
                                Keys.onEscapePressed: root.asking = null
                                Text {
                                    visible: pw.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Password"
                                    color: Qt.rgba(1, 1, 1, 0.4)
                                    font: pw.font
                                }
                            }
                        }
                        Rectangle {
                            id: go
                            signal clicked
                            width: 64; height: 28; radius: 6
                            color: pw.text.length >= 8 ? Theme.accent : Qt.rgba(1, 1, 1, 0.15)
                            Text { anchors.centerIn: parent; text: "Connect"; color: pw.text.length >= 8 ? "#10221f" : Qt.rgba(1, 1, 1, 0.5); font.family: Theme.fontList; font.pointSize: 9 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: go.clicked() }
                            onClicked: if (pw.text.length >= 8) { root.error = ""; item.modelData.connectWithPsk(pw.text); root.asking = null; }
                        }
                    }
                }
            }
        }
    }

    Text {
        visible: root.error !== ""
        leftPadding: 10
        text: root.error
        color: Theme.urgent
        font.family: Theme.fontList
        font.pointSize: 9
    }

    CardFooter { label: "Open nmtui"; onClicked: root.openTui() }
}
