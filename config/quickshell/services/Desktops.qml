pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

// Each monitor's desktops, from Hyprland's own workspaces (plain dwindle, no bspwm
// emulation): numbered ones in order, then named ones (web, gimp), then one empty
// numbered slot to go to (GNOME-like), unless the monitor already shows an empty one;
// an empty numbered desktop (the slot while you are on it) stays last, where it was.
// Hyprland makes a numbered workspace when it is first used and drops it once empty.
// The slot is numbered after every desktop in use, so a desktop made from it stays
// last (with the lowest free number it jumped to the front once used); super + N
// goes by position (hypr/scripts/desktop-nth.sh, same order), not by number.
Singleton {
    id: root

    // [{monitor, name}] for all monitors, left to right
    readonly property var all: {
        const wss = Hyprland.workspaces.values.filter(w => w.name && !w.name.startsWith("special:") && w.monitor);
        const mons = Hyprland.monitors.values.slice().sort((a, b) => a.x - b.x || a.y - b.y);   // left to right, then top to bottom (stacked screens)
        let next = Math.max(0, ...wss.filter(w => w.id > 0).map(w => w.id)) + 1;
        const out = [];
        for (const m of mons) {
            const mine = wss.filter(w => w.monitor === m)
                .sort((a, b) => root.rank(a) - root.rank(b) || (a.id > 0 ? a.id - b.id : a.name.localeCompare(b.name)));
            for (const w of mine) out.push({ monitor: m.name, name: w.name });
            const hasEmpty = mine.some(w => w.id > 0 && w.toplevels.values.length === 0);
            if (!hasEmpty) out.push({ monitor: m.name, name: String(next++) });
        }
        return out;
    }
    // numbered desktops in use, then named ones, then an empty numbered one
    function rank(w): int { return w.id <= 0 ? 1 : w.toplevels.values.length === 0 ? 2 : 0; }
    function on(monitor: string): var {
        return root.all.filter(d => d.monitor === monitor).map(d => d.name);
    }
    function monitorOf(name: string): string {
        const d = root.all.find(x => x.name === name);
        return d ? d.monitor : "";
    }
    function selector(name: string): string {
        return /^[0-9]+$/.test(name) ? name : "name:" + name;
    }
    // go to a desktop (made on its monitor if new), sliding by the bar's order (ws-go.sh)
    function focus(name: string): void {
        const args = [Theme.hyprScripts + "/ws-go.sh", name];
        const mon = root.monitorOf(name);
        if (mon) args.push(mon);
        Quickshell.execDetached(args);
    }
}
