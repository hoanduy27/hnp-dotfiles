import QtQuick
import QtQuick.Effects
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
// hover = close button, right-click = menu (show on all desktops, locked, private,
// marked: check mark when on; close),
// middle-click = close it, click a desktop = go there, scroll = previous/next
// desktop, Esc / click outside / super = close.
// Keys: arrows = select a desktop (on to the next monitor at the edge), ctrl + arrows =
// select a window of that desktop, Enter = go to the selection.
// Typing searches apps, like GNOME: the desktops give way to the matching apps (name,
// then keywords / description), arrows pick one, Enter or a click launches it, Esc
// clears the search (Esc again closes). A real text field, so fcitx5 input works.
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

    function sendTo(win: var, name: string, mon: string): void { Overview.moveTo(win, name, mon); }

    // layout changes glide (desktops appearing / going, windows re-tiled or moved) once the
    // overview is up; opening lays out at once
    property bool animate: false
    Connections {
        target: Overview
        function onOpenChanged(): void { root.animate = false; if (Overview.open) animateOn.restart(); }
    }
    Timer { id: animateOn; interval: 300; onTriggered: root.animate = true }
    component Glide: NumberAnimation { duration: 220; easing.type: Easing.OutCubic }

    function onMonitor(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focusmonitor " + root.monName + " >/dev/null && " + cmd]);
    }
    // node.sh on a given window (close keeps locked windows, flags toggle like the keys)
    function node(addr: string, args: var): void {
        Quickshell.execDetached(["env", "NODE_ADDR=0x" + addr, root.scripts + "/node.sh"].concat(args));
        refreshSoon.restart();
    }
    Timer { id: refreshSoon; interval: 150; onTriggered: Hyprland.refreshToplevels() }
    function hasTag(t: var, tag: string): bool {
        const tags = t && t.lastIpcObject ? t.lastIpcObject.tags || [] : [];
        return tags.some(x => x.replace(/\*$/, "") === tag);
    }
    function isSticky(t: var): bool { return root.hasTag(t, "sticky") || !!(t.lastIpcObject && t.lastIpcObject.pinned); }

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

    // ── app search ──────────────────────────────────────────────────────────────
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    property int resultSel: 0
    // best first: name starts with it, a word of the name does, the name contains it,
    // generic name / keywords, then description / id
    readonly property var results: {
        const q = root.query.trim().toLowerCase();
        if (!q) return [];
        const out = [], seen = {};
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay || seen[e.id]) continue;
            seen[e.id] = true;
            const name = (e.name || "").toLowerCase();
            let s = -1;
            if (name.startsWith(q)) s = 0;
            else if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) s = 1;
            else if (name.includes(q)) s = 2;
            else if ((e.genericName || "").toLowerCase().includes(q)
                     || (e.keywords || []).some(k => k.toLowerCase().startsWith(q))) s = 3;
            else if ((e.comment || "").toLowerCase().includes(q) || (e.id || "").toLowerCase().includes(q)) s = 4;
            if (s >= 0) out.push({ e: e, s: s });
        }
        out.sort((a, b) => a.s - b.s || a.e.name.localeCompare(b.e.name));
        return out.slice(0, 24).map(x => x.e);
    }
    onResultsChanged: resultSel = 0
    function entryIcon(e: var): string {
        const icon = e && e.icon ? e.icon : "application-x-executable";
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }
    function launch(e: var): void {
        if (!e) return;
        Overview.close();
        e.execute();
    }
    Connections {
        target: Overview
        function onOpenChanged(): void { search.text = ""; if (Overview.open) search.forceActiveFocus(); }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.06, 0.55)   // over Hyprland's blur (layerrule hnp-overview-still)
    }
    // fade the whole overview in each time it opens
    onVisibleChanged: {
        menu.target = null;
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
    // the search field holds the keyboard all the time: typing searches, the overview's
    // own keys are handled here first
    Rectangle {
        id: searchBox
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 14 }
        width: 420; height: 34; radius: 17
        color: Qt.rgba(1, 1, 1, search.activeFocus && root.searching ? 0.16 : 0.10)
        border.width: root.searching ? 1 : 0
        border.color: Theme.accent
        Text {
            id: glass
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: "󰍉"; color: Qt.rgba(1, 1, 1, 0.6)
            font.family: Theme.iconFont; font.pointSize: 12
        }
        TextInput {
            id: search
            anchors { left: glass.right; leftMargin: 10; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            focus: true
            color: Theme.white
            selectionColor: Theme.accent
            font.family: Theme.fontList; font.pointSize: 11
            clip: true
            onTextChanged: root.query = text
            Text {
                visible: search.text === "" && search.preeditText === ""
                anchors.verticalCenter: parent.verticalCenter
                text: "Type to search apps"
                color: Qt.rgba(1, 1, 1, 0.45)
                font: search.font
            }
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) {
                    if (search.text !== "") search.text = ""; else Overview.close();
                    e.accepted = true;
                    return;
                }
                const d = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[e.key];
                const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter;
                if (root.searching) {
                    // arrows walk the results grid, Enter launches
                    if (d) {
                        const n = root.results.length, c = results.cols;
                        if (n) root.resultSel = Math.max(0, Math.min(n - 1, root.resultSel + d[0] + d[1] * c));
                        e.accepted = true;
                    } else if (enter) {
                        root.launch(root.results[root.resultSel]);
                        e.accepted = true;
                    }
                    return;
                }
                // arrows = desktops, ctrl + arrows = windows of the selected desktop, Enter = go
                if (d) {
                    if (e.modifiers & Qt.ControlModifier) Overview.navWin(d[0], d[1]);
                    else Overview.navDesk(d[0], d[1]);
                    e.accepted = true;
                } else if (enter) {
                    Overview.activate();
                    e.accepted = true;
                }
            }
        }
    }

    // ── app results ──────────────────────────────────────────────────────────────
    Item {
        id: results
        anchors { fill: parent; margins: 60; topMargin: 80 }
        visible: root.searching
        readonly property real tile: 112
        readonly property real gap: 12
        readonly property int cols: Math.max(1, Math.min(8, Math.floor((width + gap) / (tile + gap))))
        Text {
            visible: root.results.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40
            text: "No apps match “" + root.query.trim() + "”"
            color: Qt.rgba(1, 1, 1, 0.6)
            font.family: Theme.fontList; font.pointSize: 12
        }
        Grid {
            anchors.horizontalCenter: parent.horizontalCenter
            columns: results.cols
            spacing: results.gap
            Repeater {
                model: root.results
                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === root.resultSel
                    width: results.tile; height: results.tile; radius: 14
                    color: sel ? Qt.rgba(1, 1, 1, 0.18) : tm.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                    border.width: sel ? 1 : 0
                    border.color: Theme.accent
                    Image {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 14 }
                        width: 52; height: 52
                        sourceSize: Qt.size(104, 104)
                        source: root.entryIcon(tile.modelData)
                        asynchronous: true
                    }
                    Text {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6; bottomMargin: 8 }
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.name
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        color: Theme.white
                        font.family: Theme.fontList; font.pointSize: 9
                    }
                    MouseArea {
                        id: tm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.resultSel = tile.index
                        onClicked: root.launch(tile.modelData)
                    }
                }
            }
        }
    }

    // ── grid of desktops, each a scaled copy of the monitor ───────────────────────
    Item {
        id: area
        anchors.fill: parent
        anchors.margins: 60
        visible: !root.searching           // the app results take its place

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
            model: ScriptModel { values: root.desktops }     // keeps the delegates (and their previews)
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
                Behavior on x { enabled: root.animate; Glide {} }
                Behavior on y { enabled: root.animate; Glide {} }
                // monitor -> thumbnail scale of this desktop, following its (animated) size
                readonly property real k: thumb.width / root.monW

                Rectangle {
                    id: thumb
                    width: area.thumbW
                    height: area.thumbH
                    Behavior on width { enabled: root.animate; Glide {} }
                    Behavior on height { enabled: root.animate; Glide {} }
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
                        model: ScriptModel { values: desk.wins }
                        Item {
                            id: win
                            required property var modelData
                            required property int index
                            readonly property var cell: desk.spread
                                ? Overview.spreadRect(index, desk.wins.length, thumb.width, thumb.height, ipc.size[0], ipc.size[1]) : null
                            readonly property var ipc: modelData.lastIpcObject
                            // dropped here but not moved yet: centred, at the size it was dragged
                            readonly property var landing: Overview.isMoving(modelData) ? (() => {
                                const w = Math.min(Overview.ghostW, thumb.width * 0.7), h = Math.min(Overview.ghostH, thumb.height * 0.7);
                                return [(thumb.width - w) / 2, (thumb.height - h) / 2, w, h];
                            })() : null
                            readonly property var box: landing ?? cell
                            x: box ? box[0] : (ipc.at[0] - root.monX) * desk.k
                            y: box ? box[1] : (ipc.at[1] - root.monY) * desk.k
                            width: box ? box[2] : Math.max(8, ipc.size[0] * desk.k)
                            height: box ? box[3] : Math.max(8, ipc.size[1] * desk.k)
                            Behavior on x { enabled: root.animate; Glide {} }
                            Behavior on y { enabled: root.animate; Glide {} }
                            Behavior on width { enabled: root.animate; Glide {} }
                            Behavior on height { enabled: root.animate; Glide {} }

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
                                // no blank frame: the app icon until the first frame, then a fade
                                opacity: hasContent ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                            }
                            Rectangle {   // hover / focus outline
                                anchors.fill: parent
                                radius: 6
                                color: "transparent"
                                readonly property bool sel: desk.isSel && Overview.selWin === win.modelData.address
                                border.width: sel || winMouse.containsMouse ? 3 : win.modelData.activated ? 2 : 0
                                border.color: sel ? Theme.primary : winMouse.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.5)
                            }
                            // app icon, bottom centre (inside: the desktop thumbnail clips)
                            Image {
                                id: appIcon
                                readonly property real s: Math.max(16, Math.min(40, Math.min(win.width, win.height) * 0.22))
                                visible: win.width > 36 && win.height > 36 && status === Image.Ready
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.max(4, s * 0.25) }
                                width: s; height: s
                                sourceSize: Qt.size(64, 64)
                                smooth: true
                                source: root.iconFor(win.ipc.class || "")
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    shadowEnabled: true
                                    shadowColor: Qt.rgba(0, 0, 0, 0.6)
                                    shadowBlur: 0.6
                                    shadowVerticalOffset: 1
                                }
                            }
                            opacity: Overview.dragWin === modelData ? 0.35 : 1
                            MouseArea {
                                id: winMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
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
                                        const to = Overview.dropOn, from = Overview.dragFrom, mon = Overview.dropMon;
                                        Overview.endDrag();
                                        if (to && to !== from) root.sendTo(win.modelData, to, mon);
                                        return;
                                    }
                                    if (!containsMouse) return;
                                    if (mouse.button === Qt.MiddleButton) { root.node(win.modelData.address, ["close"]); return; }
                                    if (mouse.button === Qt.RightButton) { menu.openFor(win.modelData, this, mouse.x, mouse.y); return; }
                                    root.pick(desk.modelData, win.modelData.address);
                                }
                            }
                            // close button (top right, on hover)
                            Rectangle {
                                id: closeBtn
                                readonly property real d: Math.max(16, Math.min(26, win.width * 0.16))
                                visible: (winMouse.containsMouse || closeMouse.containsMouse) && !Overview.dragWin && win.width > 40
                                anchors { top: parent.top; right: parent.right; margins: 4 }
                                width: d; height: d; radius: d / 2
                                color: closeMouse.containsMouse ? Theme.urgent : Qt.rgba(0.1, 0.1, 0.1, 0.85)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.25)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\u2715"
                                    color: Theme.white
                                    font.pixelSize: closeBtn.d * 0.5
                                }
                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.node(win.modelData.address, ["close"])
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
    readonly property bool ghostHere: Overview.ghostWin !== null
        && Overview.dragPos.x >= monX && Overview.dragPos.x < monX + monW
        && Overview.dragPos.y >= monY && Overview.dragPos.y < monY + monH
    Item {
        id: ghost
        visible: root.ghostHere
        z: 100
        // let go: a short fade and shrink where it was dropped, instead of vanishing
        opacity: Overview.dragWin ? 1 : 0
        scale: Overview.dragWin ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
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
            captureSource: Overview.ghostWin ? Overview.ghostWin.wayland : null
            live: true
            opacity: hasContent ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
    }

    // ── right-click menu of a window ───────────────────────────────────────────────
    MouseArea {      // a click anywhere else closes the menu (not the overview)
        anchors.fill: parent
        z: 199
        visible: menu.visible
        acceptedButtons: Qt.AllButtons
        onPressed: menu.target = null
        onWheel: menu.target = null
    }
    Rectangle {
        id: menu
        property var target: null          // HyprlandToplevel
        visible: target !== null && Overview.open
        z: 200
        width: 230
        height: col.implicitHeight + 12
        radius: 10
        color: Qt.rgba(0.08, 0.09, 0.10, 0.97)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        function openFor(t: var, item: Item, mx: real, my: real): void {
            const p = item.mapToItem(root.contentItem, mx, my);
            menu.x = Math.min(p.x, root.width - menu.width - 8);
            menu.y = Math.min(p.y, root.height - menu.height - 8);
            menu.target = t;
        }
        // entries: [label, kind ("toggle" | "action"), checked(), run()]
        readonly property var entries: target === null ? [] : [
            { label: "Show on all desktops", toggle: true, on: root.isSticky(target),
              run: t => (t.lastIpcObject && t.lastIpcObject.pinned)
                        ? Hyprland.dispatch("pin address:0x" + t.address)      // pinned floating (scratchpad)
                        : root.node(t.address, ["flag", "sticky"]) },
            { label: "Locked (can't be closed)", toggle: true, on: root.hasTag(target, "locked"),
              run: t => root.node(t.address, ["flag", "locked"]) },
            { label: "Private", toggle: true, on: root.hasTag(target, "private"),
              run: t => root.node(t.address, ["flag", "private"]) },
            { label: "Marked", toggle: true, on: root.hasTag(target, "marked"),
              run: t => root.node(t.address, ["flag", "marked"]) },
            { separator: true },
            { label: "Close", toggle: false, disabled: root.hasTag(target, "locked"),
              run: t => root.node(t.address, ["close"]) }
        ]
        Column {
            id: col
            x: 6; y: 6
            width: menu.width - 12
            Repeater {
                model: menu.entries
                Item {
                    id: entry
                    required property var modelData
                    width: col.width
                    height: modelData.separator ? 9 : 32
                    Rectangle {
                        visible: !!entry.modelData.separator
                        anchors.centerIn: parent
                        width: parent.width - 8; height: 1
                        color: Qt.rgba(1, 1, 1, 0.12)
                    }
                    Rectangle {
                        visible: !entry.modelData.separator
                        anchors.fill: parent
                        radius: 6
                        color: itemMouse.containsMouse && !entry.modelData.disabled ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                        Text {
                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: entry.modelData.label || ""
                            color: entry.modelData.disabled ? Theme.disabled : Theme.white
                            font.family: Theme.fontList
                            font.pixelSize: 14
                        }
                        Text {     // check mark on the right of an enabled toggle
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            visible: !!entry.modelData.toggle && !!entry.modelData.on
                            text: "\u2713"
                            color: Theme.accent
                            font.pixelSize: 16
                            font.bold: true
                        }
                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !entry.modelData.separator && !entry.modelData.disabled
                            onClicked: { const t = menu.target; menu.target = null; entry.modelData.run(t); }
                        }
                    }
                }
            }
        }
    }
}
