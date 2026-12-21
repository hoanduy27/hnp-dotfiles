pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Idle steps for the Screen card (popups/ScreenCard.qml), separately plugged in ("ac")
// and on battery ("bat"): minutes until dim / lock / screens off / suspend, 0 = never.
// Saved to ~/.config/hnp/idle.json; hypr/scripts/idle.sh turns it into hypridle's config.
Singleton {
    id: root
    readonly property var defaults: ({ ac: { dim: 4, lock: 5, off: 6, suspend: 0 },
                                       bat: { dim: 2, lock: 3, off: 4, suspend: 15 } })
    property var settings: defaults

    function get(src: string, step: string): int {
        const s = root.settings[src];
        return s && s[step] !== undefined ? s[step] : root.defaults[src][step];
    }
    function set(src: string, step: string, minutes: int): void {
        const n = JSON.parse(JSON.stringify(root.settings));
        n[src] = Object.assign({}, root.defaults[src], n[src]);
        n[src][step] = minutes;
        root.settings = n;
        file.setText(JSON.stringify(n, null, 2) + "\n");
        apply.restart();
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/hnp/idle.json"
        blockLoading: true
        atomicWrites: true
        onLoaded: { try { root.settings = JSON.parse(text()); } catch (e) {} }
    }
    // several clicks in a row restart hypridle once
    Timer {
        id: apply
        interval: 600
        onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/idle.sh", "apply"])
    }
}
