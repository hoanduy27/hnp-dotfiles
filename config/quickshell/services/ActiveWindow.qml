pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Class of the focused window (polybar internal/xwindow %class%).
Singleton {
    id: root
    property string windowClass: ""

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activewindow")
                root.windowClass = event.data.split(",")[0];
        }
    }
    Process {
        running: true
        command: ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.windowClass = JSON.parse(text).class || ""; } catch (e) { root.windowClass = ""; }
            }
        }
    }
}
