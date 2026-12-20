import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Closes the open popups on a click anywhere outside them, on any monitor: an invisible
// full-screen layer under the shell's own popups (media card: Overlay layer) that only
// exists while something is open. Window popups (htop, bluetui, the calendar, ...) sit
// below it, so it leaves a hole over each of them, and over `holes` (e.g. the media
// pill, which toggles the card itself). The click only closes: it is not passed through.
PanelWindow {
    id: catcher
    property var holes: []          // list of rect

    // window popups on this monitor, in this window's coordinates
    readonly property var windowHoles: Popups.popupWindows
        .filter(o => o.at && o.size
                && o.at[0] < screen.x + screen.width && o.at[0] + o.size[0] > screen.x
                && o.at[1] < screen.y + screen.height && o.at[1] + o.size[1] > screen.y)
        .map(o => Qt.rect(o.at[0] - screen.x, o.at[1] - screen.y, o.size[0], o.size[1]))

    visible: Popups.anyOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hnp-click-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        x: 0; y: 0; width: catcher.width; height: catcher.height
        regions: holeRegions.instances
    }
    Variants {
        id: holeRegions
        model: catcher.holes.concat(catcher.windowHoles)
        Region {
            required property var modelData
            intersection: Intersection.Subtract
            x: modelData.x; y: modelData.y; width: modelData.width; height: modelData.height
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Popups.closeAll()
    }
}
