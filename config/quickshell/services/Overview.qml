pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Window overview (tap super): open/closed state, and each monitor's desktops in
// desktops.sh order (its state file).
Singleton {
    id: root
    property bool open: false

    function toggle(): void { root.open ? root.close() : root.show(); }
    function show(): void {
        Popups.closeAll();
        Hyprland.refreshToplevels();      // window sizes/positions for the layout
        root.open = true;
    }
    function close(): void { root.open = false; }

    // [{monitor, name}, ...] in creation order (hypr/scripts/desktops.sh)
    property var desktops: []
    function desktopsOn(monitor: string): var {
        return root.desktops.filter(d => d.monitor === monitor).map(d => d.name);
    }
    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hnp-bspwm/desktops.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.desktops = JSON.parse(text()); } catch (e) {} }
    }

    // tiling re-layouts raise no event: keep window positions current while open
    Timer {
        interval: 700
        repeat: true
        running: root.open
        onTriggered: Hyprland.refreshToplevels()
    }

    // ~/.config/hypr/scripts/overview-tap.sh (super tap) and anything else
    IpcHandler {
        target: "overview"
        function toggle(): void { root.toggle(); }
        function open(): void { root.show(); }
        function close(): void { root.close(); }
        function isOpen(): bool { return root.open; }
    }
}
