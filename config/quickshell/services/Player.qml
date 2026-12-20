pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The MPRIS player shown by the media pill and card: the first one playing, else the first one.
Singleton {
    id: root

    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
    }
    readonly property string title: player ? (player.trackTitle || "Unknown Title") : ""
    readonly property string artist: player ? (player.trackArtist || "Unknown Artist") : ""

    function appIcon(): string {
        if (!player) return "";
        const de = player.desktopEntry;
        DesktopEntries.applications.values;
        const entry = de ? DesktopEntries.byId(de) : null;
        const name = entry && entry.icon ? entry.icon : (de || player.identity.toLowerCase());
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true);
    }
    // jump to the player's window
    function raise(): void { if (player && player.canRaise) player.raise(); }
    function fmt(s: real): string {
        s = Math.max(0, Math.floor(s || 0));
        return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0");
    }

    // MPRIS doesn't push position changes: poll while the card shows it
    Timer {
        interval: 500; repeat: true
        running: Popups.media && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }
}
