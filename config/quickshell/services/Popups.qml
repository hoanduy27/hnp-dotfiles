pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Open/closed state of the shell's own popups (ctrl+alt+m, the media pill).
Singleton {
    id: root
    property bool media: false
    property string mediaScreen: ""     // monitor the media card opens on

    function toggleMedia(screen: string): void {
        if (root.media && root.mediaScreen === screen) { root.media = false; return; }
        root.mediaScreen = screen;
        root.media = true;
    }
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
