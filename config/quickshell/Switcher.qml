import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services

// The alt + tab switcher (services/Switcher.qml) on the focused monitor: live previews
// in most-recently-used order, the selected one outlined. Click a window to pick it.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
            ?? Quickshell.screens[0]
    visible: Switcher.active          // up at once, so it has the keyboard when alt is released
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hnp-switcher"
    // keys: alt release (with hyprland.conf's release bind), arrows, Enter, Esc
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    mask: Region { item: Switcher.shown ? panel : null }

    function iconFor(appId: string): string {
        DesktopEntries.applications.values;
        const e = DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
        const icon = e && e.icon ? e.icon : appId;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onReleased: e => { if (e.key === Qt.Key_Alt) Switcher.commit(); }
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) Switcher.reset();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Switcher.commit();
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) Switcher.step(1);
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) Switcher.step(-1);
        }
    }

    readonly property real tileW: 260
    readonly property real tileH: 170
    readonly property int perRow: Math.max(1, Math.min(Switcher.windows.length,
                                   Math.floor((width * 0.9 - 40) / (tileW + 12))))

    Rectangle {
        id: panel
        anchors.centerIn: parent
        opacity: Switcher.shown ? 1 : 0   // a quick alt + tab never flashes it
        width: grid.width + 40
        height: grid.height + 40
        radius: 18
        color: Qt.rgba(0.06, 0.07, 0.08, 0.72)     // over Hyprland's blur (layerrule hnp-switcher)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.10)

        Grid {
            id: grid
            anchors.centerIn: parent
            columns: root.perRow
            spacing: 12
            Repeater {
                model: Switcher.windows
                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property var ipc: modelData.lastIpcObject || {}
                    readonly property bool selected: index === Switcher.index
                    width: root.tileW
                    height: root.tileH
                    radius: 12
                    color: selected ? Qt.rgba(1, 1, 1, 0.12) : tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    border.width: selected ? 3 : 0
                    border.color: Theme.accent

                    Row {
                        id: head
                        x: 10; y: 8
                        width: parent.width - 20
                        spacing: 6
                        Image {
                            width: 18; height: 18
                            sourceSize: Qt.size(18, 18)
                            source: root.iconFor(tile.ipc.class || "")
                        }
                        Text {
                            width: parent.width - 24
                            elide: Text.ElideRight
                            text: tile.modelData.title || tile.ipc.class || ""
                            color: Theme.white
                            font.family: Theme.fontList
                            font.pixelSize: 13
                        }
                    }
                    Item {
                        anchors { top: head.bottom; bottom: parent.bottom; left: parent.left; right: parent.right
                                  topMargin: 6; bottomMargin: 10; leftMargin: 10; rightMargin: 10 }
                        Image {
                            anchors.centerIn: parent
                            visible: !preview.hasContent
                            width: 48; height: 48
                            sourceSize: Qt.size(48, 48)
                            source: root.iconFor(tile.ipc.class || "")
                        }
                        ScreencopyView {
                            id: preview
                            anchors.centerIn: parent
                            constraintSize: Qt.size(parent.width, parent.height)
                            captureSource: Switcher.shown ? tile.modelData.wayland : null
                            live: true
                        }
                    }
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Switcher.pick(tile.index)
                    }
                }
            }
        }
    }
}
