pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Default sink volume/mute, pushed by scripts/volume.sh (pactl subscribe).
Singleton {
    id: root
    property int percent: 0
    property string decibels: "-inf"
    property bool muted: false

    readonly property int max: 150      // pavucontrol's slider end; raising stops here
    // step: "2%+" / "2%-" (wpctl caps a raise at max; pactl +N% had no limit)
    function setVolume(step: string): void {
        Quickshell.execDetached(["wpctl", "set-volume", "-l", String(root.max / 100), "@DEFAULT_AUDIO_SINK@", step]);
    }
    function toggleMute(): void {
        Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"]);
    }

    Process {
        running: true
        command: Theme.daemon([Theme.scripts + "/volume.sh"])
        stdout: SplitParser {
            onRead: (line) => {
                const p = line.trim().split(" ");
                if (p.length < 3) return;
                root.percent = parseInt(p[0]);
                root.decibels = p[1];
                root.muted = p[2] === "yes";
            }
        }
    }
}
