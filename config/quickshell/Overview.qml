import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services

// GNOME-like overview, one per monitor (tap super): live previews of the windows on
// this monitor's current desktop, and a strip of its desktops. Scroll = previous/next
// desktop (like super + scroll), click a window = focus it, click elsewhere / Esc /
// super again = close.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    visible: Overview.open
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hnp-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive   // Esc; hyprland binds still work

    readonly property HyprlandMonitor hmon: Hyprland.monitorFor(modelData)
    readonly property string monName: hmon ? hmon.name : ""
    readonly property HyprlandWorkspace ws: hmon ? hmon.activeWorkspace : null
    readonly property string scripts: Theme.hyprScripts

    // windows of the current desktop, top-left first (reading order)
    readonly property var windows: {
        if (!ws) return [];
        return ws.toplevels.values.filter(t => t.lastIpcObject && t.lastIpcObject.mapped !== false)
            .slice().sort((a, b) => {
                const pa = a.lastIpcObject.at || [0, 0], pb = b.lastIpcObject.at || [0, 0];
                return pa[1] - pb[1] || pa[0] - pb[0];
            });
    }

    function onMonitor(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focusmonitor " + root.monName + " >/dev/null && " + cmd]);
    }
    function entryFor(appId: string): var {
        DesktopEntries.applications.values;
        return DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
    }
    function iconFor(appId: string): string {
        const e = entryFor(appId);
        const icon = e && e.icon ? e.icon : appId;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }

    Rectangle {
        id: shade
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.06, 0.82)
    }
    // fade the whole overview in each time it opens
    contentItem.opacity: 1
    onVisibleChanged: if (visible) { contentItem.opacity = 0; fadeIn.restart(); }
    NumberAnimation { id: fadeIn; target: root.contentItem; property: "opacity"; to: 1; duration: 160; easing.type: Easing.OutCubic }

    // background: click = close, wheel = previous/next desktop of this monitor
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: Overview.close()
        property real acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y;
            if (Math.abs(acc) < 120) return;
            // wheel down = next desktop, up = previous (super + scroll)
            root.onMonitor(root.scripts + "/ws-cycle.sh " + (acc < 0 ? "next" : "prev"));
            acc = 0;
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Overview.close()
    }

    // ── desktop strip ───────────────────────────────────────────────────────────
    Row {
        id: strip
        anchors.top: parent.top
        anchors.topMargin: 48
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10
        Repeater {
            model: Overview.desktopsOn(root.monName)
            Rectangle {
                id: chip
                required property string modelData
                readonly property bool current: root.ws && root.ws.name === modelData
                readonly property int count: {
                    const w = Hyprland.workspaces.values.find(x => x.name === modelData);
                    return w ? w.toplevels.values.length : 0;
                }
                width: Math.max(56, label.implicitWidth + 28)
                height: 34
                radius: 17
                color: current ? Theme.accent : chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                border.width: 0
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: chip.modelData + (chip.count ? "  " + "•".repeat(Math.min(chip.count, 5)) : "")
                    color: chip.current ? "#10221f" : Theme.foreground
                    font.family: Theme.fontList
                    font.pixelSize: 14
                    font.bold: chip.current
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.onMonitor(root.scripts + "/desktops.sh focus '" + chip.modelData + "'")
                }
            }
        }
    }

    // ── windows of the current desktop ─────────────────────────────────────────
    Item {
        id: area
        anchors { top: strip.bottom; bottom: parent.bottom; left: parent.left; right: parent.right
                  topMargin: 36; bottomMargin: 70; leftMargin: 70; rightMargin: 70 }

        readonly property int n: root.windows.length
        readonly property int cols: n <= 1 ? 1 : n <= 4 ? 2 : Math.ceil(Math.sqrt(n))
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real cellW: width / cols
        readonly property real cellH: height / rows

        Text {
            visible: area.n === 0
            anchors.centerIn: parent
            text: "No windows on this desktop"
            color: Theme.disabled
            font.family: Theme.fontList
            font.pixelSize: 18
        }

        Repeater {
            model: root.windows
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property var ipc: modelData.lastIpcObject
                readonly property int row: Math.floor(index / area.cols)
                readonly property int col: index % area.cols
                // centre the last, shorter row
                readonly property int inRow: row === area.rows - 1 ? area.n - row * area.cols : area.cols
                x: (area.width - inRow * area.cellW) / 2 + col * area.cellW
                y: row * area.cellH
                width: area.cellW
                height: area.cellH

                // window size scaled into the cell (never above 1:1), title underneath
                readonly property real srcW: ipc && ipc.size ? ipc.size[0] : 800
                readonly property real srcH: ipc && ipc.size ? ipc.size[1] : 500
                readonly property real k: Math.min(1, (width - 40) / srcW, (height - 64) / srcH)

                Rectangle {
                    id: frame
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -12
                    width: cell.srcW * cell.k + 8
                    height: cell.srcH * cell.k + 8
                    radius: 12
                    color: "transparent"
                    border.width: 3
                    border.color: tileMouse.containsMouse ? Theme.accent
                                : cell.modelData.activated ? Qt.rgba(1, 1, 1, 0.35) : "transparent"
                    scale: tileMouse.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    ScreencopyView {
                        id: preview
                        anchors.fill: parent
                        anchors.margins: 4
                        captureSource: Overview.open ? cell.modelData.wayland : null
                        live: true
                    }
                    // no capture (yet): app icon on a tile
                    Rectangle {
                        anchors.fill: preview
                        visible: !preview.hasContent
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.06)
                        Image {
                            anchors.centerIn: parent
                            width: 64; height: 64
                            sourceSize: Qt.size(64, 64)
                            source: root.iconFor(cell.ipc ? cell.ipc.class || "" : "")
                        }
                    }
                }

                Row {
                    anchors.top: frame.bottom
                    anchors.topMargin: 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Image {
                        width: 20; height: 20
                        sourceSize: Qt.size(20, 20)
                        anchors.verticalCenter: parent.verticalCenter
                        source: root.iconFor(cell.ipc ? cell.ipc.class || "" : "")
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, cell.width - 70)
                        elide: Text.ElideRight
                        text: cell.modelData.title || (cell.ipc ? cell.ipc.class : "")
                        color: Theme.white
                        font.family: Theme.fontList
                        font.pixelSize: 14
                    }
                }

                MouseArea {
                    id: tileMouse
                    anchors.fill: frame
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: mouse => {
                        const addr = "address:0x" + cell.modelData.address;
                        if (mouse.button === Qt.MiddleButton) { Hyprland.dispatch("closewindow " + addr); return; }
                        Hyprland.dispatch("focuswindow " + addr);
                        Overview.close();
                    }
                }
            }
        }
    }
}
