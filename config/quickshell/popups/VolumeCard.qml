import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs

// Sound card (bar volume pill), pavucontrol's main tabs in a popup:
//   Playback  apps playing: volume, mute, which output they use
//   Recording apps recording: the same, with inputs
//   Output Devices / Input Devices: volume, mute, the default one
// Volumes go to 150 %, like pavucontrol. Its Configuration tab (card profiles) is left
// to pavucontrol itself, one click away at the bottom.
Column {
    id: root
    property bool shown: false              // the card is open: track nodes and meter only then
    property string tab: "output"          // the first tab
    signal openPavucontrol
    // Playback / Recording show how many apps are in them, e.g. "Recording 1"
    width: 396                              // 4 tabs of 98 px: "Output Devices" needs 92
    spacing: 6

    // lazy, like the bluetooth / wifi cards: header first, rows right after
    property bool ready: false
    onShownChanged: { ready = false; if (shown) fill.restart(); }
    Timer { id: fill; interval: 16; onTriggered: root.ready = true }

    function cls(n: var): string { return n && n.properties ? (n.properties["media.class"] || "") : ""; }
    // the shell's own streams (level meters) are not apps of the user's
    function ours(n: var): bool {
        const p = n.properties || {};
        return /quickshell/i.test(p["application.name"] || "") || /quickshell|^qs$/.test(p["application.process.binary"] || "");
    }
    readonly property var audio: Pipewire.nodes.values.filter(n => n.audio !== null)
    readonly property var sinks: audio.filter(n => cls(n) === "Audio/Sink")
    readonly property var sources: audio.filter(n => /^Audio\/Source/.test(cls(n)))
    readonly property var playback: audio.filter(n => cls(n) === "Stream/Output/Audio" && !ours(n))
    readonly property var recording: audio.filter(n => cls(n) === "Stream/Input/Audio" && !ours(n))
    // properties / volumes of a node are only live while it is tracked
    PwObjectTracker { objects: root.shown ? root.audio : [] }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink !== null && sink.audio !== null && sink.audio.muted

    CardHeader {
        icon: root.muted ? "󰝟" : "󰕾"
        title: "Sound"
        note: root.sink ? (root.sink.description || root.sink.nickname || root.sink.name) : ""
        checked: !root.muted                        // the switch = sound on / muted
        onToggled: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
    }

    Segmented {
        selected: root.tab
        model: [
            { value: "output", label: "Output Devices" },
            { value: "input", label: "Input Devices" },
            { value: "playback", label: "Playback" + (root.playback.length ? " " + root.playback.length : "") },
            { value: "recording", label: "Recording" + (root.recording.length ? " " + root.recording.length : "") }
        ]
        onPicked: (v) => root.tab = v
    }

    readonly property var rows: !ready ? []
        : tab === "playback" ? playback : tab === "recording" ? recording
        : tab === "output" ? sinks : sources

    Text {
        visible: root.ready && root.rows.length === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 12; bottomPadding: 12
        text: root.tab === "playback" ? "No app is playing sound"
            : root.tab === "recording" ? "No app is recording"
            : "No devices"
        color: Qt.rgba(1, 1, 1, 0.6)
        font.family: Theme.fontList
        font.pointSize: 9
    }

    // long lists scroll
    Flickable {
        width: parent.width
        height: Math.min(list.height, 380)
        contentHeight: list.height
        clip: true
        interactive: list.height > height
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: list
            width: parent.width
            spacing: 8
            Repeater {
                model: root.rows
                AudioNodeRow {
                    required property var modelData
                    node: modelData
                    isStream: root.tab === "playback" || root.tab === "recording"
                    // recording: inputs, then the outputs' monitors (as pavucontrol offers)
                    devices: root.tab === "playback" ? root.sinks : root.tab === "recording" ? root.sources.concat(root.sinks) : []
                    metering: root.shown
                }
            }
        }
    }

    CardFooter { label: "Open pavucontrol"; onClicked: root.openPavucontrol() }
}
