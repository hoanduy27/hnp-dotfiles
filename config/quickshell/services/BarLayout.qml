pragma Singleton
import QtQuick
import Quickshell

// Where the bar's pieces go on each screen, from the space they need, not from the screen's
// orientation. The usual top row: left part (5 % .. 35 % of the width), wifi · bluetooth
// pills centred, the top-right part ending at 95 %. On a screen too narrow for that
// (portrait, small, or scaled up), the pills would hit a neighbour: that screen is
// "compact", the pills move to the bottom (left of volume + media) and the left part
// grows up to the top-right part.
Singleton {
    id: root
    readonly property real gap: 8
    property var rightWidth: ({})         // screen name -> width of the top-right part
    property var pillsWidth: ({})         // screen name -> width of the wifi · bluetooth pills

    function setRight(screen: string, w: real): void {
        if (root.rightWidth[screen] === w) return;
        const n = Object.assign({}, root.rightWidth); n[screen] = w; root.rightWidth = n;
    }
    function setPills(screen: string, w: real): void {
        if (root.pillsWidth[screen] === w) return;
        const n = Object.assign({}, root.pillsWidth); n[screen] = w; root.pillsWidth = n;
    }
    function right(screen: string): real { return root.rightWidth[screen] ?? 0; }

    // the centred pills would overlap the left part or the top-right part
    function compact(screen: string, width: real): bool {
        const p = root.pillsWidth[screen] ?? 0, r = root.right(screen);
        if (!p) return false;                 // not measured yet
        return width * 0.35 + root.gap > width / 2 - p / 2
            || width / 2 + p / 2 + root.gap > width * 0.95 - r;
    }
}
