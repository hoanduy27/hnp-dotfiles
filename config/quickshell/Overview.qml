import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services

// Window overview, one per monitor (tap super): every desktop of this monitor that
// has windows (plus the first empty one), as a small copy of the screen with its
// windows as live previews at their real tiled positions.
// Click a window = focus it, drag it onto another desktop = move it there,
// middle-click = close it, click a desktop = go there, scroll = previous/next
// desktop, Esc / click outside / super = close.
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
    readonly property string current: hmon && hmon.activeWorkspace ? hmon.activeWorkspace.name : ""
    // desktops that have windows, plus the first empty one (somewhere to go, like GNOME)
    readonly property var desktops: {
        let emptyShown = false;
        return Overview.desktopsOn(monName).filter(d => {
            if (root.windowsOf(d).length > 0) return true;
            if (emptyShown) return false;
            return emptyShown = true;
        });
    }
    readonly property string scripts: Theme.hyprScripts
    // logical size and position of this monitor (window `at` is in global logical pixels)
    readonly property real monW: modelData.width
    readonly property real monH: modelData.height
    readonly property real monX: hmon ? hmon.x : 0
    readonly property real monY: hmon ? hmon.y : 0

    // drag a window onto another desktop (node.sh to-desktop: bspwm-style insertion,
    // creates the desktop on its monitor if needed)
    property var dragWin: null          // HyprlandToplevel being dragged
    property string dragFrom: ""
    property string dropOn: ""          // desktop under the pointer while dragging
    function deskAt(item: Item, x: real, y: real): string {
        const p = item.mapToItem(area, x, y);
        const d = area.childAt(p.x, p.y);
        return d && d.deskName !== undefined ? d.deskName : "";
    }
    function sendTo(win: var, name: string): void {
        const sel = /^[0-9]+$/.test(name) ? name : "name:" + name;
        Quickshell.execDetached([root.scripts + "/node.sh", "to-desktop", "0x" + win.address, sel]);
    }

    function onMonitor(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focusmonitor " + root.monName + " >/dev/null && " + cmd]);
    }
    function goTo(name: string): void {
        root.onMonitor(root.scripts + "/desktops.sh focus '" + name.replace(/'/g, "") + "'");
    }
    function windowsOf(name: string): var {
        const w = Hyprland.workspaces.values.find(x => x.name === name);
        if (!w) return [];
        // floating windows last, so they are drawn above the tiled ones
        return w.toplevels.values.filter(t => t.lastIpcObject && t.lastIpcObject.at && t.lastIpcObject.mapped !== false)
            .slice().sort((a, b) => (a.lastIpcObject.floating ? 1 : 0) - (b.lastIpcObject.floating ? 1 : 0));
    }
    function iconFor(appId: string): string {
        DesktopEntries.applications.values;
        const e = DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
        const icon = e && e.icon ? e.icon : appId;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.06, 0.82)
    }
    // fade the whole overview in each time it opens
    onVisibleChanged: {
        root.dragWin = null; root.dropOn = "";
        if (visible) { contentItem.opacity = 0; fadeIn.restart(); }
    }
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

    // ── grid of desktops, each a scaled copy of the monitor ───────────────────────
    Item {
        id: area
        anchors.fill: parent
        anchors.margins: 60

        readonly property int n: Math.max(1, root.desktops.length)
        readonly property real gap: 28
        readonly property real labelH: 30
        // pick the column count that gives the largest thumbnails
        readonly property var fit: {
            let best = { cols: 1, w: 0 };
            for (let c = 1; c <= n; c++) {
                const r = Math.ceil(n / c);
                const w = Math.min((width - (c - 1) * gap) / c,
                                   ((height - (r - 1) * gap) / r - labelH) * root.monW / root.monH);
                if (w > best.w) best = { cols: c, w: w };
            }
            return best;
        }
        readonly property int cols: fit.cols
        readonly property int rows: Math.ceil(n / cols)
        readonly property real thumbW: fit.w
        readonly property real thumbH: thumbW * root.monH / root.monW
        readonly property real k: thumbW / root.monW          // monitor -> thumbnail scale

        Repeater {
            model: root.desktops
            Item {
                id: desk
                required property string modelData
                required property int index
                readonly property string deskName: modelData
                readonly property bool isCurrent: modelData === root.current
                readonly property bool isDrop: root.dragWin !== null && root.dropOn === modelData && modelData !== root.dragFrom
                readonly property var wins: root.windowsOf(modelData)
                readonly property int row: Math.floor(index / area.cols)
                readonly property int col: index % area.cols
                readonly property int inRow: row === area.rows - 1 ? area.n - row * area.cols : area.cols
                width: area.thumbW
                height: area.thumbH + area.labelH
                x: (area.width - inRow * area.thumbW - (inRow - 1) * area.gap) / 2 + col * (area.thumbW + area.gap)
                y: (area.height - area.rows * height - (area.rows - 1) * area.gap) / 2 + row * (height + area.gap)

                Rectangle {
                    id: thumb
                    width: area.thumbW
                    height: area.thumbH
                    radius: 10
                    clip: true
                    color: desk.isDrop ? Qt.rgba(0.48, 0.89, 0.81, 0.18)
                         : Qt.rgba(1, 1, 1, deskMouse.containsMouse && !root.dragWin ? 0.10 : 0.05)
                    border.width: desk.isCurrent || desk.isDrop ? 3 : 1
                    border.color: desk.isDrop ? Theme.primary : desk.isCurrent ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)

                    // empty part of the desktop: go there
                    MouseArea {
                        id: deskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { root.goTo(desk.modelData); Overview.close(); }
                    }

                    Text {
                        visible: desk.wins.length === 0
                        anchors.centerIn: parent
                        text: "empty"
                        color: Theme.disabled
                        font.family: Theme.fontList
                        font.pixelSize: 13
                    }

                    Repeater {
                        model: desk.wins
                        Item {
                            id: win
                            required property var modelData
                            readonly property var ipc: modelData.lastIpcObject
                            x: (ipc.at[0] - root.monX) * area.k
                            y: (ipc.at[1] - root.monY) * area.k
                            width: Math.max(8, ipc.size[0] * area.k)
                            height: Math.max(8, ipc.size[1] * area.k)

                            Rectangle {
                                anchors.fill: parent
                                radius: 6
                                color: Qt.rgba(1, 1, 1, 0.06)
                                Image {
                                    anchors.centerIn: parent
                                    readonly property real s: Math.min(48, parent.width * 0.5, parent.height * 0.5)
                                    width: s; height: s
                                    sourceSize: Qt.size(48, 48)
                                    source: root.iconFor(win.ipc.class || "")
                                }
                            }
                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: Overview.open ? win.modelData.wayland : null
                                live: true
                            }
                            Rectangle {   // hover / focus outline
                                anchors.fill: parent
                                radius: 6
                                color: "transparent"
                                border.width: winMouse.containsMouse ? 3 : win.modelData.activated ? 2 : 0
                                border.color: winMouse.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.5)
                            }
                            opacity: root.dragWin === modelData ? 0.35 : 1
                            MouseArea {
                                id: winMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                property point start
                                onPressed: mouse => start = Qt.point(mouse.x, mouse.y)
                                onPositionChanged: mouse => {
                                    if (!(mouse.buttons & Qt.LeftButton)) return;
                                    if (!root.dragWin && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8) return;
                                    if (!root.dragWin) {
                                        root.dragFrom = desk.modelData;
                                        ghost.grab = Qt.point(start.x / width, start.y / height);
                                        ghost.width = width; ghost.height = height;
                                        root.dragWin = win.modelData;
                                    }
                                    const p = mapToItem(root.contentItem, mouse.x, mouse.y);
                                    ghost.x = p.x - ghost.grab.x * ghost.width;
                                    ghost.y = p.y - ghost.grab.y * ghost.height;
                                    root.dropOn = root.deskAt(this, mouse.x, mouse.y);
                                }
                                onReleased: mouse => {
                                    const addr = "address:0x" + win.modelData.address;
                                    if (root.dragWin) {
                                        const to = root.dropOn;
                                        root.dragWin = null; root.dropOn = "";
                                        if (to && to !== root.dragFrom) root.sendTo(win.modelData, to);
                                        return;
                                    }
                                    if (!containsMouse) return;
                                    if (mouse.button === Qt.MiddleButton) { Hyprland.dispatch("closewindow " + addr); return; }
                                    Hyprland.dispatch("focuswindow " + addr);
                                    Overview.close();
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.top: thumb.bottom
                    anchors.topMargin: 8
                    anchors.horizontalCenter: thumb.horizontalCenter
                    text: desk.modelData + (desk.wins.length ? "  ·  " + desk.wins.length : "")
                    color: desk.isCurrent ? Theme.accent : Theme.foreground
                    font.family: Theme.fontList
                    font.pixelSize: 14
                    font.bold: desk.isCurrent
                }
            }
        }
    }

    // the window being dragged follows the pointer
    Item {
        id: ghost
        property point grab
        visible: root.dragWin !== null
        z: 100
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 2
            border.color: Theme.primary
        }
        ScreencopyView {
            anchors.fill: parent
            anchors.margins: 2
            captureSource: root.dragWin ? root.dragWin.wayland : null
            live: true
        }
    }
}
