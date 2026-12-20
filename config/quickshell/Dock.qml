import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.bar

// Replaces plank (X11-only) with its settings from dconf:
// dock1 on eDP-1, position top, alignment center, hide-mode auto (autohide),
// icon-size 48, theme Transparent, zoom off. Items: the plank launchers in
// dock-items order, then running apps that are not pinned. Left click
// launches / focuses / cycles windows, middle click opens a new instance.
PanelWindow {
    id: dock
    screen: Array.from(Quickshell.screens).find(s => s.name === "eDP-1") ?? Quickshell.screens[0]
    color: "transparent"
    anchors { top: true }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: row.implicitWidth + 16
    implicitHeight: iconSize + 18
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hnp-dock"

    readonly property int iconSize: 48
    // plank unhide-delay=100: the edge must be held that long; hide-delay=200 after leaving
    property bool shown: hoverDock.hovered || edgeHeld || hideDelay.running || menuOpen
    property bool edgeHeld: false
    property list<string> pinnedIds: []

    // hidden: only a 1 px strip at the top edge reacts to the pointer
    mask: Region { item: dock.shown ? content : trigger }
    Item {
        id: trigger; width: parent.width; height: 1
        HoverHandler {
            id: hoverEdge
            onHoveredChanged: {
                if (hovered) unhideDelay.restart();
                else { unhideDelay.stop(); if (dock.edgeHeld) hideDelay.restart(); dock.edgeHeld = false; }
            }
        }
    }
    Timer { id: unhideDelay; interval: 100; onTriggered: dock.edgeHeld = true }
    Timer { id: hideDelay; interval: 200 }

    property var menuFor: null      // item whose right-click menu is open
    property bool menuOpen: menuFor !== null

    Process {   // plank launchers, in the dock's own order
        id: launchers
        running: true
        command: ["sh", "-c", 'dir=~/.config/plank/dock1/launchers; ' +
            'order=$(gsettings get net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/ dock-items 2>/dev/null | tr -d "[]\' " | tr , "\\n"); ' +
            '[ -n "$order" ] || order=$(ls "$dir"); ' +
            'for f in $order; do sed -n "s|^Launcher=file://||p" "$dir/$f"; done']
        stdout: StdioCollector {
            onStreamFinished: dock.pinnedIds = text.split("\n").filter(l => l.length)
                .map(p => p.replace(/^.*\//, "").replace(/\.desktop$/, ""))
        }
    }

    // .desktop files are scanned asynchronously: read `applications` so lookups re-run when they arrive
    function entryFor(appId) {
        DesktopEntries.applications.values;
        return DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
    }
    function iconFor(entry, id) {
        const icon = entry && entry.icon ? entry.icon : id;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
    }
    function windowsOf(id) {
        return ToplevelManager.toplevels.values.filter(t => {
            const e = entryFor(t.appId);
            return t.appId.toLowerCase() === id.toLowerCase() || (e && e.id === id);
        });
    }
    readonly property var items: {
        const out = pinnedIds.map(id => ({ id: id, pinned: true }));
        for (const t of ToplevelManager.toplevels.values) {
            const e = entryFor(t.appId);
            const id = e ? e.id : t.appId;
            if (!out.some(o => o.id.toLowerCase() === id.toLowerCase()))
                out.push({ id: id, pinned: false });
        }
        return out;
    }

    // picom rounded (corner-radius 10) and faded (inactive-opacity 0.85) the plank window too
    Rounded {
        blurVeil: false   // picom did not blur plank (blur-background-exclude)
        Item {
            id: content
            width: parent.width
            height: parent.height
            y: dock.shown ? 0 : -height
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            HoverHandler { id: hoverDock; onHoveredChanged: if (!hovered) hideDelay.restart() }

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: dock.items
                    Item {
                        id: item
                        required property var modelData
                        readonly property var entry: dock.entryFor(modelData.id)
                        readonly property var wins: dock.windowsOf(modelData.id)
                        width: dock.iconSize; height: dock.iconSize + 10

                        Image {
                            id: icon
                            y: 8
                            width: dock.iconSize; height: dock.iconSize
                            sourceSize: Qt.size(dock.iconSize * 2, dock.iconSize * 2)
                            source: dock.iconFor(item.entry, item.modelData.id)
                            visible: false   // drawn by the ShaderEffect below
                        }
                        ShaderEffect {   // plank's hover: lighten 0.2, linear over ITEM_HOVER_DURATION 150 ms (no zoom: zoom-enabled false)
                            x: icon.x; y: icon.y; width: icon.width; height: icon.height
                            property variant source: icon
                            property real lighten: mouse.containsMouse ? 0.2 : 0
                            Behavior on lighten { NumberAnimation { duration: 150 } }
                            fragmentShader: Qt.resolvedUrl("shaders/lighten.frag.qsb")
                        }
                        Row {   // running indicators (top edge, like plank at position top)
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 1
                            spacing: 3
                            Repeater {
                                model: Math.min(item.wins.length, 3)
                                Rectangle { width: 5; height: 5; radius: 2.5; color: Theme.accent }
                            }
                        }
                        readonly property bool pinned: modelData.pinned

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onClicked: (ev) => {
                                if (ev.button === Qt.RightButton) { dock.menuFor = item; return; }
                                const w = item.wins;
                                if (ev.button === Qt.MiddleButton || w.length === 0) {
                                    if (item.entry) item.entry.execute();
                                    return;
                                }
                                const i = w.findIndex(t => t.activated);
                                w[(i + 1) % w.length].activate();
                            }
                        }
                    }
                }
            }
        }
    }

    // plank-style item menu: desktop actions, Keep in Dock, open windows, Close All
    PopupWindow {
        id: menu
        visible: dock.menuOpen
        grabFocus: true
        anchor.item: dock.menuFor
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        implicitWidth: 240
        implicitHeight: col.implicitHeight + 8
        color: "transparent"
        onVisibleChanged: if (!visible) dock.menuFor = null

        readonly property var it: dock.menuFor
        readonly property var entries: {
            const it = menu.it;
            if (!it) return [];
            const out = [];
            for (const a of (it.entry ? it.entry.actions : []))
                out.push({ text: a.name, run: () => a.execute() });
            if (out.length) out.push({ sep: true });
            out.push({ text: (it.pinned ? "✓ " : "    ") + "Keep in Dock",
                       run: () => { Quickshell.execDetached([Theme.scripts + "/dock-pin.sh", it.pinned ? "unpin" : "pin", it.modelData.id]);
                                    pinReload.restart(); } });
            if (it.wins.length) {
                out.push({ sep: true });
                for (const w of it.wins) out.push({ text: w.title || it.modelData.id, run: () => w.activate() });
                out.push({ sep: true });
                out.push({ text: "Close All", run: () => it.wins.forEach(w => w.close()) });
            }
            return out;
        }

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: "#ee1f2335"
            border.color: "#414868"
            Column {
                id: col
                x: 4; y: 4
                width: parent.width - 8
                Repeater {
                    model: menu.entries
                    Item {
                        required property var modelData
                        width: col.width
                        height: modelData.sep ? 7 : 26
                        Rectangle {
                            visible: !!parent.modelData.sep
                            anchors.centerIn: parent; width: parent.width - 8; height: 1; color: "#414868"
                        }
                        Rectangle {
                            visible: !parent.modelData.sep
                            anchors.fill: parent; radius: 4
                            color: rowMouse.containsMouse ? Theme.accent : "transparent"
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 8; width: parent.width - 16; elide: Text.ElideRight
                                text: parent.parent.modelData.text || ""
                                color: rowMouse.containsMouse ? "#1a1b26" : "#c0caf5"
                                font.family: Theme.font; font.pointSize: 10
                            }
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: { parent.parent.modelData.run(); dock.menuFor = null; }
                            }
                        }
                    }
                }
            }
        }
    }
    Timer { id: pinReload; interval: 300; onTriggered: launchers.running = true }
}
