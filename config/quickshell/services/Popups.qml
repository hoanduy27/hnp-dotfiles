pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Open/closed state of the shell's own popups (ctrl+alt+m, bar middle-click).
Singleton {
    id: root
    property bool media: false

    IpcHandler {
        target: "media"
        function toggle(): void { root.media = !root.media; }
        function open(): void { root.media = true; }
        function close(): void { root.media = false; }
    }
}
