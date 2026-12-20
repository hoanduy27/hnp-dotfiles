pragma Singleton
import QtQuick
import Quickshell

// Top row, laid out from the right (landscape monitors):
//   left bar (5 % ..) | center bar | status pills (wifi, bluetooth, volume) | media pill (.. 95 %)
// MediaPill.qml places the status pills left of the media pill and publishes where they
// start; CenterBar.qml ends `gap` px before that and publishes its modules' width; both it
// and LeftBar.qml use centerLeft() for where it starts, so the bars never overlap whatever the titles' lengths.
Singleton {
    id: root
    readonly property int gap: 24    // center bar .. status pills
    property var groupLeft: ({})     // monitor name -> x where the status pills start
    property var centerWidth: ({})   // monitor name -> width of the center bar's modules
    function setGroupLeft(mon: string, x: real): void {
        if (root.groupLeft[mon] === x) return;
        const n = Object.assign({}, root.groupLeft); n[mon] = x; root.groupLeft = n;
    }
    function setCenterWidth(mon: string, w: real): void {
        if (root.centerWidth[mon] === w) return;
        const n = Object.assign({}, root.centerWidth); n[mon] = w; root.centerWidth = n;
    }
    // where the center bar starts: at 35 %, or further left when its modules need the room
    function centerLeft(mon: string, screenWidth: real): real {
        const right = (root.groupLeft[mon] ?? Math.round(screenWidth * 0.72) + root.gap) - root.gap;
        return Math.round(Math.min(screenWidth * 0.35, right - (root.centerWidth[mon] ?? 0)));
    }
}
