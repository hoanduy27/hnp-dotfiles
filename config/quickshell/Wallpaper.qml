import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Background layer: a random image per monitor (feh --bg-fill --randomize). When the
// next image has loaded it fades in on top of the current one, which stays fully
// drawn underneath, so the fade never dips through black.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    color: "black"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hnp-wallpaper"

    property bool showA: true   // which image is (or is becoming) the visible one

    Connections {
        target: Wallpapers
        function onGenerationChanged() {
            const next = Wallpapers.pick();
            if (!next) return;
            if (root.showA) b.source = next; else a.source = next;
        }
    }

    function fadeIn(img: Image, other: Image): void {
        fade.stop();
        other.opacity = 1;      // a fade cut short: the old image shows fully underneath
        other.z = 0;
        img.z = 1;
        img.opacity = 0;
        fade.target = img;
        fade.start();
        root.showA = img === a;
    }

    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0; to: 1
        duration: 800
        easing.type: Easing.InOutQuad
    }

    Image {
        id: a
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, root.height)
        onStatusChanged: if (status === Image.Ready && source != "" && !root.showA) root.fadeIn(a, b)
    }
    Image {
        id: b
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, root.height)
        onStatusChanged: if (status === Image.Ready && source != "" && root.showA) root.fadeIn(b, a)
    }
}
