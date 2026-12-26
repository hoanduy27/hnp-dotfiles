pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs

// The equalizer's levels, read straight from cava (modules/Equalizer.qml draws them).
// cava listens to the default output's monitor (what is playing) and prints a line of
// numbers per frame ("3;5;7;2;...", 0..7). It runs only while a player plays: with
// nothing playing the bars are flat anyway. Switching the default output restarts it on
// the new monitor. (Was scripts/cava.sh: polybar text, a sed per frame, a pactl poll
// every second.)
Singleton {
    id: root
    readonly property int bars: 7             // shown: the upper half of cava's 14 bands
    readonly property int range: 7            // ascii_max_range: 8 levels, as before
    property var values: []

    readonly property bool active: Player.player !== null && Player.player.isPlaying
    readonly property string source: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.name + ".monitor" : "auto"
    readonly property string configPath: Quickshell.env("XDG_RUNTIME_DIR") + "/qs_cava_config"
    readonly property string config: [
        "[general]", "bars = " + root.bars * 2,
        "[input]", "method = pulse", "source = " + root.source,
        "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii",
        "ascii_max_range = " + root.range,
        "[smooth]", "noise_reduction = 50", "integral = 77", ""
    ].join("\n")

    // stop, then start again: for a new default output (new config), or after cava ended on
    // its own while still wanted (e.g. the output it listened to went away), a second later
    property bool restarting: false
    function restart(): void { root.restarting = true; Qt.callLater(() => root.restarting = false); }
    onSourceChanged: if (cava.running) root.restart()
    Timer { id: retry; interval: 1000; onTriggered: if (root.active && !cava.running) root.restart() }

    Process {
        id: cava
        running: root.active && !root.restarting
        // the shell writes the config and becomes cava (exec), so stopping this stops cava;
        // Theme.daemon: cava goes with Quickshell even if Quickshell dies without stopping it
        command: Theme.daemon(["sh", "-c", 'printf "%s" "$1" > "$2" && exec cava -p "$2"',
                               "sh", root.config, root.configPath])
        stdout: SplitParser {
            onRead: (line) => {
                const n = line.split(";").filter(s => s !== "");
                root.values = n.slice(-root.bars).map(s => (Number(s) + 1) / (root.range + 1));
            }
        }
        onRunningChanged: if (!running) root.values = []
        onExited: if (root.active && !root.restarting) retry.start()
    }
}
