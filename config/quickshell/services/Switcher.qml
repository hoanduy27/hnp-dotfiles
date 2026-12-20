pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Windows-style alt + tab: hold alt, tab / shift + tab walk the windows in most-recently-
// used order, releasing alt focuses the selected one; a quick alt + tab flips to the
// previous window. Like Windows' default ("only the desktop I'm using"), the list is the
// windows on the desktops currently shown (one per monitor).
// hyprland.conf: alt + tab / alt + shift + tab call next / prev, a pass-through release
// bind on alt calls commit; the switcher window also commits on alt release itself.
Singleton {
    id: root
    property bool active: false      // alt is held, a switch is in progress
    property bool shown: false       // the panel is drawn (after a short delay; the window
                                     // itself is up while active, to get the keyboard)
    property var windows: []         // HyprlandToplevel, most recently used first
    property int index: 0

    function visibleWorkspaces(): var {
        return Hyprland.monitors.values.map(m => m.activeWorkspace ? m.activeWorkspace.name : "");
    }
    // most recently focused first: addresses (hex, no 0x) from Hyprland's focus events,
    // seeded from focusHistoryID at start (lastIpcObject lags behind focus changes)
    property var mru: []
    function touch(addr: string): void {
        if (!addr) return;
        root.mru = [addr].concat(root.mru.filter(a => a !== addr));
    }
    function rank(t: var): int {
        const i = root.mru.indexOf(t.address);
        return i >= 0 ? i : 10000 + (t.lastIpcObject ? t.lastIpcObject.focusHistoryID || 0 : 0);
    }
    function collect(): var {
        const ws = root.visibleWorkspaces();
        return Hyprland.toplevels.values.filter(t => {
            const w = t.workspace;
            return w && ws.includes(w.name) && !(t.lastIpcObject && t.lastIpcObject.mapped === false);
        }).sort((a, b) => root.rank(a) - root.rank(b));
    }
    Component.onCompleted: seed.running = true
    Process {
        id: seed
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const seen = JSON.parse(text).sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                        .map(c => c.address.replace(/^0x/, ""));
                    root.mru = root.mru.concat(seen.filter(a => !root.mru.includes(a)));
                } catch (e) {}
            }
        }
    }

    function step(dir: int): void {
        if (!root.active) {
            root.windows = root.collect();
            if (root.windows.length === 0) { root.reset(); return; }
            root.active = true;
            root.index = 0;
            showDelay.restart();
        }
        const n = root.windows.length;
        root.index = ((root.index + dir) % n + n) % n;
    }
    function commit(): void {
        if (!root.active) return;
        root.target = root.windows[root.index] ?? null;
        root.reset();
        // focus once the switcher is gone: while it holds the keyboard, Hyprland would hand
        // focus back to the previous window when it unmaps
        focusLater.restart();
    }
    property var target: null
    Timer {
        id: focusLater
        interval: 60
        onTriggered: { if (root.target) Hyprland.dispatch("focuswindow address:0x" + root.target.address); root.target = null; }
    }
    function pick(i: int): void { root.index = i; root.commit(); }
    function reset(): void {
        showDelay.stop();
        root.active = false;
        root.shown = false;
    }

    // a quick alt + tab flips windows without flashing the switcher, as on Windows
    Timer { id: showDelay; interval: 120; onTriggered: root.shown = root.active }

    Connections {
        target: Hyprland
        function onRawEvent(ev: var): void {
            if (ev.name === "activewindowv2") root.touch(ev.data.replace(/^0x/, ""));
            if (ev.name === "closewindow") root.mru = root.mru.filter(a => a !== ev.data.replace(/^0x/, ""));
            if (root.active && ev.name === "closewindow") {
                const cur = root.windows[root.index];
                root.windows = root.windows.filter(t => t.address !== ev.data.replace(/^0x/, ""));
                if (root.windows.length === 0) { root.reset(); return; }
                const i = root.windows.indexOf(cur);
                root.index = i >= 0 ? i : Math.min(root.index, root.windows.length - 1);
            }
        }
    }

    IpcHandler {
        target: "switcher"
        function next(): void { root.step(1); }
        function prev(): void { root.step(-1); }
        function commit(): void { root.commit(); }
        function cancel(): void { root.reset(); }
    }
}
