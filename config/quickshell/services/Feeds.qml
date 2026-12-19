pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// The polybar custom/script modules, reused unchanged: their stdout still
// carries polybar %{F..}/%{B..} tags, rendered by PolybarText.
Singleton {
    id: root
    property string bluetooth: ""
    property string cava: ""
    property string notification: ""
    property string nowplaying: ""

    function run(script: string, args: list<string>): void {
        Quickshell.execDetached([Theme.scripts + "/" + script].concat(args));
    }

    // tail = true modules
    Process {
        running: true
        command: [Theme.scripts + "/bluetooth.sh"]
        stdout: SplitParser { onRead: (l) => root.bluetooth = l }
    }
    Process {
        running: true
        command: [Theme.scripts + "/cava.sh"]
        stdout: SplitParser { onRead: (l) => root.cava = l }
    }
    // launch.sh used to (re)start this alongside the bar
    Process {
        running: true
        command: [Theme.scripts + "/notification-watcher.sh"]
    }

    // interval modules
    Process {
        id: notif
        command: [Theme.scripts + "/notification.sh"]
        stdout: StdioCollector { onStreamFinished: root.notification = text.trim() }
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: notif.running = true }

    Process {
        id: player
        command: [Theme.scripts + "/player-mpris-simple.sh"]
        stdout: StdioCollector { onStreamFinished: root.nowplaying = text.trim() }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: player.running = true }

    // refresh right after a click instead of waiting for the next poll
    function refreshNotification(): void { notifDelay.restart(); }
    Timer { id: notifDelay; interval: 300; onTriggered: notif.running = true }
}
