import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services

// Window overview, one per monitor (tap super): every desktop of this monitor that
// has windows (plus the first empty one), as a small copy of the screen with its
// windows as live previews at their real tiled positions (a monocle/fullscreen
// desktop is spread out in a grid instead, so the windows under it can be picked).
// Click a window = focus it, drag it onto another desktop (any monitor) = move it,
// middle-click = close it, click a desktop = go there, scroll = previous/next
// desktop, Esc / click outside / super = close.
// Keys: arrows = select a desktop (on to the next monitor at the edge), ctrl + arrows =
// select a window of that desktop, Enter = go to the selection.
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

    // drag a window onto another desktop, on any monitor (node.sh to-desktop:
    // bspwm-style insertion, creates the desktop on its monitor if needed)
    readonly property bool pointerHere: Overview.dragWin !== null
        && Overview.dragPos.x >= monX && Overview.dragPos.x < monX + monW
        && Overview.dragPos.y >= monY && Overview.dragPos.y < monY + monH
    Connections {
        target: Overview
        function onDragPosChanged(): void {
            if (!root.pointerHere) return;
            const p = root.contentItem.mapToItem(area, Overview.dragPos.x - root.monX, Overview.dragPos.y - root.monY);
            const d = area.childAt(p.x, p.y);
            Overview.dropMon = root.monName;
            Overview.dropOn = d && d.deskName !== undefined ? d.deskName : "";
        }
    }
    readonly property var grid: ({ list: root.desktops, cols: area.cols, x: root.monX })
    onGridChanged: Overview.setGrid(root.monName, root.grid)

    function sendTo(win: var, name: string): void {
        const sel = /^[0-9]+$/.test(name) ? name : "name:" + name;
        Quickshell.execDetached([root.scripts + "/node.sh", "to-desktop", "0x" + win.address, sel]);
    }

    function onMonitor(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focusmonitor " + root.monName + " >/dev/null && " + cmd]);
    }
    // go to a desktop / window: through Overview.activate(), which acts after the overview
    // has closed (while it holds the keyboard, Hyprland would hand focus straight back)
    function pick(desk: string, addr: string): void {
        Overview.selMon = root.monName;
        Overview.selDesk = desk;
        Overview.selWin = addr;
        Overview.activate();
    }
    function windowsOf(name: string): var { return Overview.windowsOn(name); }
    function iconFor(appId: string): string {
        DesktopEntries.applications.values;
        const e = DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
        const icon = e && e.icon ? e.icon : appId;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.06, 0.55)   // over Hyprland's blur (layerrule hnp-overview-still)
    }
    // fade the whole overview in each time it opens
    onVisibleChanged: {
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
        // arrows = desktops, ctrl + arrows = windows of the selected desktop, Enter = go
        Keys.onPressed: e => {
            const d = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[e.key];
            if (d) {
                if (e.modifiers & Qt.ControlModifier) Overview.navWin(d[0], d[1]);
                else Overview.navDesk(d[0], d[1]);
                e.accepted = true;
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                Overview.activate();
                e.accepted = true;
            }
        }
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
                readonly property bool isSel: Overview.selMon === root.monName && Overview.selDesk === modelData
                readonly property bool isDrop: Overview.dragWin !== null && Overview.dropMon === root.monName
                                               && Overview.dropOn === modelData && modelData !== Overview.dragFrom
                readonly property var wins: root.windowsOf(modelData)
                readonly property bool spread: Overview.spread(wins)   // monocle: grid, not real positions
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
                         : Qt.rgba(1, 1, 1, deskMouse.containsMouse && !Overview.dragWin ? 0.10 : 0.05)
                    border.width: desk.isCurrent || desk.isDrop || desk.isSel ? 3 : 1
                    border.color: desk.isDrop || (desk.isSel && !Overview.selWin) ? Theme.primary
                                : desk.isCurrent ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)

                    // empty part of the desktop: go there
                    MouseArea {
                        id: deskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.pick(desk.modelData, "")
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
                            required property int index
                            readonly property var cell: desk.spread
                                ? Overview.spreadRect(index, desk.wins.length, thumb.width, thumb.height, ipc.size[0], ipc.size[1]) : null
                            readonly property var ipc: modelData.lastIpcObject
                            x: cell ? cell[0] : (ipc.at[0] - root.monX) * area.k
                            y: cell ? cell[1] : (ipc.at[1] - root.monY) * area.k
                            width: cell ? cell[2] : Math.max(8, ipc.size[0] * area.k)
                            height: cell ? cell[3] : Math.max(8, ipc.size[1] * area.k)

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
                                readonly property bool sel: desk.isSel && Overview.selWin === win.modelData.address
                                border.width: sel || winMouse.containsMouse ? 3 : win.modelData.activated ? 2 : 0
                                border.color: sel ? Theme.primary : winMouse.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.5)
                            }
                            opacity: Overview.dragWin === modelData ? 0.35 : 1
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
                                    if (!Overview.dragWin && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8) return;
                                    if (!Overview.dragWin) {
                                        Overview.dragFrom = desk.modelData;
                                        Overview.grab = Qt.point(start.x / width, start.y / height);
                                        Overview.ghostW = width; Overview.ghostH = height;
                                        Overview.dragWin = win.modelData;
                                    }
                                    // may be outside this monitor: the press keeps the pointer here
                                    const p = mapToItem(root.contentItem, mouse.x, mouse.y);
                                    Overview.dropOn = "";     // set again by the overview under the pointer
                                    Overview.dragPos = Qt.point(p.x + root.monX, p.y + root.monY);
                                }
                                onReleased: mouse => {
                                    const addr = "address:0x" + win.modelData.address;
                                    if (Overview.dragWin) {
                                        const to = Overview.dropOn, from = Overview.dragFrom;
                                        Overview.endDrag();
                                        if (to && to !== from) root.sendTo(win.modelData, to);
                                        return;
                                    }
                                    if (!containsMouse) return;
                                    if (mouse.button === Qt.MiddleButton) { Hyprland.dispatch("closewindow " + addr); return; }
                                    root.pick(desk.modelData, win.modelData.address);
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

    // the window being dragged follows the pointer, on whichever monitor it is
    Item {
        id: ghost
        visible: root.pointerHere
        z: 100
        width: Overview.ghostW
        height: Overview.ghostH
        x: Overview.dragPos.x - root.monX - Overview.grab.x * width
        y: Overview.dragPos.y - root.monY - Overview.grab.y * height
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
            captureSource: Overview.dragWin ? Overview.dragWin.wayland : null
            live: true
        }
    }
}
