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
        const m = Hyprland.focusedMonitor;
        root.selMon = m ? m.name : "";
        root.selDesk = m && m.activeWorkspace ? m.activeWorkspace.name : "";
        const a = Hyprland.activeToplevel;
        root.selWin = a && a.workspace && a.workspace.name === root.selDesk ? a.address : "";
        root.open = true;
    }
    // closing without picking anything (Esc, super, click outside): the overview gave the
    // keyboard back and Hyprland refocused the window from before it opened, so a window
    // dragged to another desktop lost the focus there and the old desktop came back.
    // Focus the last dragged window again once the overview is gone.
    function close(): void {
        root.endDrag();
        if (root.open && root.followAddr !== "" && !root.picking) {
            root.pendingWin = root.followAddr; root.pendingDesk = ""; root.pendingMon = "";
            root.pendingNoWarp = true;     // after a drag the pointer stays where you left it
            activateLater.restart();
        }
        root.followAddr = "";
        root.open = false;
    }
    property string followAddr: ""       // last window dragged to another desktop
    property bool picking: false         // activate() closes with its own target

    // dragging a window preview, shared by the overviews of all monitors: the press
    // stays with the monitor it started on, the others draw the preview and their
    // drop target from the global pointer position
    property var dragWin: null          // HyprlandToplevel
    property string dragFrom: ""        // its desktop
    property point dragPos              // pointer, global logical pixels
    property point grab                 // where the preview was grabbed, 0..1
    property real ghostW: 0
    property real ghostH: 0
    property string dropMon: ""         // monitor and desktop under the pointer
    property string dropOn: ""
    function endDrag(): void { root.dragWin = null; root.dropMon = ""; root.dropOn = ""; }
    // the ghost outlives the drag by a short fade (Overview.qml), so it doesn't just vanish
    property var ghostWin: null
    onDragWinChanged: { if (root.dragWin) { root.ghostWin = root.dragWin; ghostFade.stop(); } else if (root.ghostWin) ghostFade.restart(); }
    Timer { id: ghostFade; interval: 200; onTriggered: root.ghostWin = null }

    // a window dropped on another desktop is drawn there at once; node.sh moves it a moment
    // later and the next refreshes give its real place (the tiles glide there)
    property var moving: ({})            // address -> desktop name
    function moveTo(t: var, name: string, mon: string): void {
        const m = Object.assign({}, root.moving); m[t.address] = name; root.moving = m;
        root.followAddr = t.address;
        // the selection goes along (it is what Enter / the highlight act on)
        const d = root.desktops.find(x => x.name === name);
        root.selMon = mon || (d ? d.monitor : root.selMon);
        root.selDesk = name;
        root.selWin = t.address;
        const sel = /^[0-9]+$/.test(name) ? name : "name:" + name;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/nowarp.sh", Quickshell.env("HOME") + "/.config/hypr/scripts/node.sh", "to-desktop", "0x" + t.address, sel, "follow", mon || ""]);   // focus goes along; mon: see node.sh
        refreshA.restart(); refreshB.restart(); settle.restart();
    }
    // still on its way (Hyprland hasn't moved it yet)
    function isMoving(t: var): bool {
        const to = root.moving[t.address];
        return to !== undefined && !(t.workspace && t.workspace.name === to);
    }
    Timer { id: refreshA; interval: 120; onTriggered: Hyprland.refreshToplevels() }
    Timer { id: refreshB; interval: 400; onTriggered: { Hyprland.refreshToplevels(); root.syncFollow(); } }
    Timer { id: settle; interval: 1500; onTriggered: { root.moving = ({}); root.syncFollow(); } }
    // the dropped-on empty desktop may have been renamed meanwhile (dynamic desktops):
    // keep the selection on the desktop the window really is on
    function syncFollow(): void {
        if (!root.open || root.followAddr === "" || root.selWin !== root.followAddr) return;
        const t = Hyprland.toplevels.values.find(w => w.address === root.followAddr);
        const ws = t && t.workspace;
        if (!ws || ws.name.startsWith("special:")) return;
        root.selDesk = ws.name;
        if (ws.monitor) root.selMon = ws.monitor.name;
    }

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

    // ── keyboard: arrows = desktops (grid, then the next monitor), ctrl + arrows = windows
    // of the selected desktop, Enter = go there. Each monitor's overview publishes its grid.
    property string selMon: ""
    property string selDesk: ""
    property string selWin: ""           // address (hex, no 0x); "" = the desktop itself
    property var grids: ({})             // monitor -> { list: [desktop names], cols, x }
    function setGrid(mon: string, g: var): void {
        const n = Object.assign({}, root.grids); n[mon] = g; root.grids = n;
    }
    function navDesk(dx: int, dy: int): void {
        const g = root.grids[root.selMon];
        if (!g || g.list.length === 0) return;
        let i = Math.max(0, g.list.indexOf(root.selDesk));
        const col = i % g.cols, row = Math.floor(i / g.cols);
        root.selWin = "";
        if (dy) {
            const j = (row + dy) * g.cols + col;
            if (row + dy >= 0 && row + dy < Math.ceil(g.list.length / g.cols)) root.selDesk = g.list[Math.min(j, g.list.length - 1)];
            return;
        }
        const nc = col + dx, j = row * g.cols + nc;
        if (nc >= 0 && nc < g.cols && j < g.list.length) { root.selDesk = g.list[j]; return; }
        // past the edge: the monitor on that side, same row, its nearest column
        const mons = Object.keys(root.grids).filter(m => root.grids[m].list.length)
            .sort((a, b) => root.grids[a].x - root.grids[b].x);
        const other = mons[mons.indexOf(root.selMon) + dx];
        if (!other) return;
        const o = root.grids[other], orow = Math.min(row, Math.ceil(o.list.length / o.cols) - 1);
        const first = orow * o.cols, last = Math.min(first + o.cols, o.list.length) - 1;
        root.selMon = other;
        root.selDesk = o.list[dx > 0 ? first : last];
    }
    // a desktop with a maximized/fullscreen window (monocle) is shown spread out, one
    // grid cell per window, so the windows under it can be picked too
    function spread(wins: var): bool {
        return wins.some(t => t.lastIpcObject && t.lastIpcObject.fullscreen > 0);
    }
    // cell i of n in a W x H area: [x, y, w, h], window aspect kept
    function spreadRect(i: int, n: int, W: real, H: real, ww: real, wh: real): var {
        const gap = 6, cols = Math.ceil(Math.sqrt(n)), rows = Math.ceil(n / cols);
        const cw = (W - gap * (cols + 1)) / cols, ch = (H - gap * (rows + 1)) / rows;
        const k = Math.min(cw / Math.max(1, ww), ch / Math.max(1, wh));
        const w = ww * k, h = wh * k;
        const col = i % cols, row = Math.floor(i / cols);
        return [gap + col * (cw + gap) + (cw - w) / 2, gap + row * (ch + gap) + (ch - h) / 2, w, h];
    }
    // windows of a desktop as drawn: floating ones last, so they are drawn above the tiled
    function windowsOn(name: string): var {
        const w = Hyprland.workspaces.values.find(x => x.name === name);
        const moving = root.moving;
        const list = (w ? w.toplevels.values : []).filter(t => t.lastIpcObject && t.lastIpcObject.at && t.lastIpcObject.mapped !== false
                                                           && !(moving[t.address] !== undefined && moving[t.address] !== name));
        for (const addr in moving) {          // dropped here, not moved yet
            if (moving[addr] !== name || list.some(t => t.address === addr)) continue;
            const t = Hyprland.toplevels.values.find(x => x.address === addr);
            if (t && t.lastIpcObject && t.lastIpcObject.at) list.push(t);
        }
        return list.sort((a, b) => (a.lastIpcObject.floating ? 1 : 0) - (b.lastIpcObject.floating ? 1 : 0));
    }
    function navWin(dx: int, dy: int): void {
        const wins = root.windowsOn(root.selDesk);
        if (wins.length === 0) return;
        const cur = wins.find(t => t.address === root.selWin);
        if (!cur) { root.selWin = (wins.find(t => t.activated) ?? wins[0]).address; return; }
        // centres as drawn: grid cells on a spread (monocle) desktop, else real positions
        const sp = root.spread(wins);
        const c = t => {
            const o = t.lastIpcObject;
            if (sp) { const r = root.spreadRect(wins.indexOf(t), wins.length, 1000, 1000, o.size[0], o.size[1]); return [r[0] + r[2] / 2, r[1] + r[3] / 2]; }
            return [o.at[0] + o.size[0] / 2, o.at[1] + o.size[1] / 2];
        };
        const [cx, cy] = c(cur);
        let best = null, bestD = Infinity;
        for (const t of wins) {
            if (t === cur) continue;
            const [x, y] = c(t);
            const along = dx ? (x - cx) * dx : (y - cy) * dy;      // distance in the arrow's direction
            if (along <= 1) continue;
            const d = along + 2 * Math.abs(dx ? y - cy : x - cx);  // prefer windows in line
            if (d < bestD) { bestD = d; best = t; }
        }
        if (best) root.selWin = best.address;
    }
    function activate(): void {
        root.pendingWin = root.selWin;
        root.pendingDesk = root.selDesk;
        root.pendingMon = root.selMon;
        root.pendingNoWarp = false;
        root.picking = true;
        root.close();
        root.picking = false;
        activateLater.restart();     // after the overview gives the keyboard back (see Switcher)
    }
    property string pendingWin
    property string pendingDesk
    property string pendingMon
    property bool pendingNoWarp: false
    Timer {
        id: activateLater
        interval: 60
        onTriggered: {
            if (root.pendingWin && root.pendingNoWarp)
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/nowarp.sh",
                                         "hyprctl", "dispatch", "focuswindow", "address:0x" + root.pendingWin]);
            else if (root.pendingWin) Hyprland.dispatch("focuswindow address:0x" + root.pendingWin);
            else if (root.pendingDesk)
                Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focusmonitor \"$1\" >/dev/null && ~/.config/hypr/scripts/desktops.sh focus \"$2\"",
                                         "sh", root.pendingMon, root.pendingDesk]);
        }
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
        // the overview's keys, for scripts: left|right|up|down, win-left|..., enter
        function key(k: string): void {
            const d = { left: [-1, 0], right: [1, 0], up: [0, -1], down: [0, 1] }[k.replace(/^win-/, "")];
            if (k === "enter") root.activate();
            else if (d && k.startsWith("win-")) root.navWin(d[0], d[1]);
            else if (d) root.navDesk(d[0], d[1]);
        }
        function selection(): string { return root.selMon + " " + root.selDesk + " " + root.selWin; }
        // what a drag does, for scripts and tests (ADDR hex without 0x, X Y global logical px):
        //   dropTarget ADDR X Y  -> "MONITOR DESKTOP" the pointer at X Y would drop on
        //   drop ADDR DESKTOP    -> drop it there (moves it, focus follows)
        function dropTarget(addr: string, x: string, y: string): string {
            const t = Hyprland.toplevels.values.find(w => w.address === addr);
            if (!t || !root.open) return "no window / overview closed";
            root.dragWin = t;
            root.dropOn = "";
            root.dragPos = Qt.point(parseFloat(x), parseFloat(y));
            const r = root.dropMon + " " + root.dropOn;
            root.endDrag();
            return r;
        }
        function drop(addr: string, desk: string): string {
            const t = Hyprland.toplevels.values.find(w => w.address === addr);
            if (!t) return "no window";
            const d = root.desktops.find(x => x.name === desk);    // the monitor, as a drag knows it
            root.moveTo(t, desk, d ? d.monitor : "");
            return "ok";
        }
        function isOpen(): bool { return root.open; }
    }
}
