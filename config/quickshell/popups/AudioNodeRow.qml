import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs

// One line of the sound card, for a PipeWire node:
//   stream (an app playing / recording): app icon, app name + what it plays, the device it
//     uses (click: pick another, moved with pactl), volume
//   device (output / input): its name, default or not (click: make it the default), volume
Column {
    id: root
    required property var node
    property bool isStream: false
    property var devices: []              // where a stream can go (sinks / sources)
    property bool metering: false         // live level under the slider (card open)
    property bool picking: false
    width: parent ? parent.width : 296
    spacing: 0

    function label(n: var): string {
        if (!n) return "";
        const s = n.description || n.nickname || n.name || "?";
        // an output picked by a recording stream is its monitor (what it plays)
        return root.isStream && !root.playback && n.properties["media.class"] === "Audio/Sink" ? "Monitor of " + s : s;
    }
    readonly property var props: node ? node.properties : ({})
    readonly property bool isDefault: !isStream && node !== null
        && (node === Pipewire.defaultAudioSink || node === Pipewire.defaultAudioSource)
    readonly property bool playback: isStream && props["media.class"] === "Stream/Output/Audio"

    // the device a stream is linked to: the other end of its link groups (Pipewire's own
    // list; PwNodeLinkTracker came back empty here). Never another stream, e.g. a meter.
    readonly property var device: {
        if (!isStream) return null;
        for (const g of Pipewire.linkGroups.values) {
            const me = root.playback ? g.source : g.target;
            const other = root.playback ? g.target : g.source;
            if (me === root.node && other && !other.isStream && /^Audio\/(Sink|Source)/.test(other.properties["media.class"] || "")) return other;
        }
        return null;
    }
    PwNodePeakMonitor { id: peak; node: root.node; enabled: root.metering }

    function appIcon(): string {
        const id = props["application.icon-name"] || props["application.id"] || props["application.process.binary"] || props["application.name"] || "";
        if (!id) return "";
        DesktopEntries.applications.values;
        const e = DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id);
        const icon = e && e.icon ? e.icon : id;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true);
    }
    function moveTo(d: var): void {
        root.picking = false;
        const serial = String(props["object.serial"] || "");
        if (!serial || !d) return;
        const target = !root.playback && d.properties["media.class"] === "Audio/Sink" ? d.name + ".monitor" : d.name;
        Quickshell.execDetached(["pactl", root.playback ? "move-sink-input" : "move-source-output", serial, target]);
    }

    Item {
        width: parent.width
        height: 34
        Item {
            id: ic
            x: 6; width: 22; height: 22
            anchors.verticalCenter: parent.verticalCenter
            Image {
                id: img
                anchors.fill: parent
                sourceSize: Qt.size(44, 44)
                source: root.isStream ? root.appIcon() : ""
                visible: status === Image.Ready
            }
            Text {
                anchors.centerIn: parent
                visible: !img.visible
                text: root.isStream ? (root.playback ? "󰝚" : "󰍬")
                    : root.props["media.class"] === "Audio/Sink" ? (/bluez/.test(root.node.name) ? "󰋋" : /hdmi/.test(root.node.name) ? "󰡁" : "󰓃")
                    : "󰍬"
                color: root.isDefault ? Theme.accent : Theme.white
                font.family: Theme.iconFont; font.pointSize: 13
            }
        }
        Column {
            anchors { left: ic.right; leftMargin: 10; right: side.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.isStream ? (root.props["application.name"] || root.label(root.node)) : root.label(root.node)
                color: Theme.white
                font.family: Theme.fontList; font.pointSize: 10
                font.bold: root.isDefault
            }
            Text {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: root.isStream ? (root.props["media.name"] || "") : root.isDefault ? "Default" : ""
                color: Qt.rgba(1, 1, 1, 0.6)
                font.family: Theme.fontList; font.pointSize: 8
            }
        }
        // stream: its device (click to pick another); device: make it the default
        Text {
            id: side
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, root.isStream ? 130 : 90)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignRight
            text: root.isStream ? (root.label(root.device) || "—") + " 󰅀"
                : root.isDefault ? "󰄬" : "Set default"
            color: sideMouse.containsMouse ? Theme.accent : root.isDefault ? Theme.accent : Qt.rgba(1, 1, 1, 0.65)
            font.family: root.isStream || !root.isDefault ? Theme.fontList : Theme.iconFont
            font.pointSize: root.isStream || !root.isDefault ? 8 : 11
            MouseArea {
                id: sideMouse
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                enabled: root.isStream ? root.devices.length > 1 : !root.isDefault
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (root.isStream) { root.picking = !root.picking; return; }
                    if (root.props["media.class"] === "Audio/Sink") Pipewire.preferredDefaultAudioSink = root.node;
                    else Pipewire.preferredDefaultAudioSource = root.node;
                }
            }
        }
    }
    // the device list of a stream
    Repeater {
        model: root.picking ? root.devices : []
        Rectangle {
            required property var modelData
            readonly property bool current: modelData === root.device
            x: 36; width: root.width - 42; height: 24; radius: 6
            color: m.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
            Text {
                anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: (current ? "󰄬  " : "     ") + root.label(modelData)
                color: current ? Theme.accent : Theme.white
                font.family: Theme.fontList; font.pointSize: 9
            }
            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.moveTo(modelData) }
        }
    }
    VolumeSlider {
        visible: root.node && root.node.audio
        value: root.node && root.node.audio ? root.node.audio.volume : 0
        muted: root.node && root.node.audio ? root.node.audio.muted : false
        level: root.metering ? Math.cbrt(peak.peak) : -1     // on the volume's (cubic) scale
        onMoved: (v) => { if (root.node.audio) root.node.audio.volume = Math.max(0, Math.min(max, v)); }
        onMuteClicked: if (root.node.audio) root.node.audio.muted = !root.node.audio.muted
    }
}
