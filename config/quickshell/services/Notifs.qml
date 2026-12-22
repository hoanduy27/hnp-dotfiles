pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification daemon (replaces dunst in Hyprland; hyprland.conf masks dunst's
// unit so D-Bus can't start it): every notification is kept for the centre
// (popups/NotificationCard.qml) until dismissed, and shown as a toast (Toasts.qml)
// unless Do Not Disturb is on. Critical ones stay on screen until dismissed.
Singleton {
    id: root
    readonly property var list: server.trackedNotifications.values.slice().reverse()   // newest first
    readonly property int count: server.trackedNotifications.values.length
    property bool dnd: false
    property var toasts: []                 // shown now, newest first
    property var times: ({})                // notification id -> arrival (ms)
    property real now: Date.now()           // for "5 min ago", ticks every 30 s

    function setDnd(v: bool): void {
        root.dnd = v;
        state.setText(JSON.stringify({ dnd: v }));
        if (v) root.toasts = [];
    }
    function dropToast(n: var): void { root.toasts = root.toasts.filter(t => t !== n); }
    function dismiss(n: var): void { root.dropToast(n); n.dismiss(); }
    function clearAll(): void {
        root.toasts = [];
        for (const n of server.trackedNotifications.values.slice()) n.dismiss();
    }
    // click on a notification: its default action if it has one, then it's done
    function activate(n: var): void {
        const a = n.actions.find(a => a.identifier === "default");
        if (a) a.invoke();
        if (!n.resident) root.dismiss(n); else root.dropToast(n);
    }
    function ago(n: var): string {
        const t = root.times[n.id];
        if (!t) return "";
        const m = Math.floor((root.now - t) / 60000);
        if (m < 1) return "now";
        if (m < 60) return m + " min ago";
        const h = Math.floor(m / 60);
        return h < 24 ? h + " h ago" : Math.floor(h / 24) + " d ago";
    }
    function icon(n: var): string {
        if (n.image) return n.image;
        const i = n.appIcon || "";
        if (i.startsWith("/")) return "file://" + i;
        if (i.startsWith("file://") || i.startsWith("image://")) return i;
        if (i) return Quickshell.iconPath(i, true);
        const e = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : null;
        return e && e.icon ? Quickshell.iconPath(e.icon, true) : "";
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;                         // transient ones expire with their toast (Toasts.qml)
            const t = Object.assign({}, root.times); t[n.id] = Date.now(); root.times = t;
            n.closed.connect(() => root.dropToast(n));
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.toasts = [n].concat(root.toasts.filter(x => x !== n)).slice(0, 4);
        }
    }

    FileView {
        id: state
        path: Quickshell.env("HOME") + "/.local/state/hnp/notifs.json"
        blockLoading: true
        atomicWrites: true
        onLoaded: { try { root.dnd = !!JSON.parse(text()).dnd; } catch (e) {} }
    }
    Timer { running: true; repeat: true; interval: 30000; onTriggered: root.now = Date.now() }
}
