pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Open/closed state of the shell's own popups (ctrl+alt+m, the media pill), and the
// window popups the bar opens (bluetui / nmtui terminals, the yad calendar and
// power menu; not htop, which is often kept open to watch). While any of them is open, a click outside closes it (ClickCatcher).
Singleton {
    id: root
    property bool media: false
    property string mediaScreen: ""     // monitor the media card opens on

    function toggleMedia(screen: string): void {
        if (root.media && root.mediaScreen === screen) { root.media = false; return; }
        root.mediaScreen = screen;
        root.media = true;
    }
    // ── window popups ────────────────────────────────────────────────────────
    function isPopupWindow(o: var): bool {
        if (!o || !o.class || !o.mapped) return false;
        // Theme.popupTerm; htop (cpu / ram) stays open on outside clicks, to keep watching it
        if (o.class === "polybar-popup") return o.initialTitle !== "htop";
        // yad --class only sets the X class: on Wayland both yad popups are class "yad"
        return /^(yad|calendar|power)$/.test(o.class)
            && (o.title === "Calendar" || o.title === "System Logout");
    }
    readonly property var popupWindows: Hyprland.toplevels.values
        .map(t => t.lastIpcObject).filter(o => root.isPopupWindow(o))
    readonly property bool anyOpen: root.media || root.popupWindows.length > 0

    // the click-outside action: close everything that's open
    function closeAll(): void {
        root.media = false;
        for (const o of root.popupWindows) Hyprland.dispatch("closewindow address:" + o.address);
    }

    // lastIpcObject (class, title, at, size) is only fetched on refreshToplevels()
    Connections {
        target: Hyprland
        function onRawEvent(ev: var): void {
            if (/^(openwindow|closewindow|movewindow|movewindowv2|changefloatingmode|windowtitle|windowtitlev2|pin)$/.test(ev.name))
                Hyprland.refreshToplevels();
        }
    }
    // a popup being dragged or resized raises no event: keep its hole in the catcher current
    Timer {
        interval: 500
        repeat: true
        running: root.popupWindows.length > 0
        onTriggered: Hyprland.refreshToplevels()
    }
    Component.onCompleted: Hyprland.refreshToplevels()

    function focusedScreen(): string {
        return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name
             : (Quickshell.screens.length ? Quickshell.screens[0].name : "");
    }

    IpcHandler {
        target: "media"
        function toggle(): void { root.toggleMedia(root.focusedScreen()); }
        function open(): void { root.mediaScreen = root.focusedScreen(); root.media = true; }
        function close(): void { root.media = false; }
    }
}
