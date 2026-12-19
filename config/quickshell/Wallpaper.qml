import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Background layer: a random image per monitor (feh --bg-fill --randomize),
// cross-faded on every change.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    color: "black"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hnp-wallpaper"

    property bool showA: true

    Connections {
        target: Wallpapers
        function onGenerationChanged() {
            const next = Wallpapers.pick();
            if (!next) return;
            if (root.showA) b.source = next; else a.source = next;
        }
    }

    Image {
        id: a
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, root.height)
        opacity: root.showA ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready && source != "" && !root.showA) root.showA = true
    }
    Image {
        id: b
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, root.height)
        opacity: root.showA ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready && source != "" && root.showA) root.showA = false
    }
}
