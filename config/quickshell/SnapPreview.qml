import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// Edge-snap preview (hypr/scripts/snap.sh): while a floating window is dragged to a screen
// edge or corner, the area it will snap to is shown on that monitor. Click-through.
Scope {
    id: root
    property var snap: null        // {monitor, x, y, w, h} in global logical pixels

    FileView {
        id: file
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hnp-bspwm/snap.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.snap = JSON.parse(text()); } catch (e) { root.snap = null; } }
        onLoadFailed: root.snap = null
    }
    // the file disappears when the drag leaves the edge / ends
    Timer {
        interval: 100; repeat: true; running: root.snap !== null
        onTriggered: file.reload()
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool here: root.snap !== null && root.snap.monitor === modelData.name
            visible: here || box.opacity > 0
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "hnp-snap"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}                       // never takes the pointer

            property rect target: Qt.rect(0, 0, 0, 0)
            onHereChanged: if (here) {
                // grow from the pointer side: start from the new area at once if hidden
                const r = Qt.rect(root.snap.x - modelData.x, root.snap.y - modelData.y, root.snap.w, root.snap.h);
                if (box.opacity === 0) { box.x = r.x + r.width / 2; box.y = r.y + r.height / 2; box.width = 0; box.height = 0; }
            }
            Connections {
                target: root
                function onSnapChanged(): void {
                    if (win.here) win.target = Qt.rect(root.snap.x - win.modelData.x, root.snap.y - win.modelData.y, root.snap.w, root.snap.h);
                }
            }

            Rectangle {
                id: box
                x: win.target.x; y: win.target.y
                width: win.target.width; height: win.target.height
                opacity: win.here ? 1 : 0
                radius: 10
                color: Qt.rgba(0.48, 0.89, 0.81, 0.22)        // Theme.accent, translucent
                border.width: 2
                border.color: Theme.accent
                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
        }
    }
}
