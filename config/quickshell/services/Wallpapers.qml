pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// `feh --bg-fill --randomize ~/Pictures/Wallpapers/*`, every 900 s
// (bspwm/change_wallpaper.sh), on super+alt+w and on the bar button.
Singleton {
    id: root
    property list<string> files: []
    property int generation: 0

    function random(): void { lister.running = true; }

    function pick(): string {
        return files.length ? "file://" + files[Math.floor(Math.random() * files.length)] : "";
    }

    Process {
        id: lister
        running: true
        command: ["find", Theme.home + "/Pictures/Wallpapers", "-maxdepth", "1", "-type", "f",
                  "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png",
                  "-o", "-iname", "*.webp", "-o", "-iname", "*.bmp", "-o", "-iname", "*.avif", ")"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.files = text.split("\n").filter(s => s.length > 0);
                root.generation++;
            }
        }
    }

    Timer { interval: 900 * 1000; running: true; repeat: true; onTriggered: root.random() }

    IpcHandler {
        target: "wallpaper"
        function random(): void { root.random(); }
    }
}
