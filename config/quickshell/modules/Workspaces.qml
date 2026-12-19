import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

// internal/xworkspaces with pin-workspaces = true, on top of bspwm's
// dynamic desktops: the monitor's desktops in order, plus one trailing empty
// desktop when none is empty yet (clicking it creates a fresh one).
Row {
    id: root
    required property var screen
    property real size: 9
    height: parent ? parent.height : 18

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var items: {
        const ws = Hyprland.workspaces.values.filter(w =>
            w.monitor === root.monitor && !w.name.startsWith("special:"));
        ws.sort((a, b) => ((a.id < 0) - (b.id < 0)) || (Math.abs(a.id) - Math.abs(b.id)));
        const out = ws.map(w => ({ ws: w }));
        if (!ws.some(w => w.id > 0 && w.toplevels.values.length === 0)) out.push({ ws: null });
        return out;
    }

    function newDesktop() {
        const ids = Hyprland.workspaces.values.map(w => w.id).filter(i => i > 0);
        Hyprland.dispatch("workspace " + ((ids.length ? Math.max(...ids) : 0) + 1));
    }

    Repeater {
        model: root.items
        Module {
            id: cell
            required property var modelData
            readonly property var ws: modelData.ws
            readonly property bool focused: ws !== null && root.monitor !== null && root.monitor.activeWorkspace === ws
            readonly property bool occupied: ws !== null && ws.toplevels.values.length > 0
            color: Theme.background
            padding: 1
            leftAction: () => { if (cell.ws) cell.ws.activate(); else root.newDesktop(); }

            BarText {
                id: glyph
                size: root.size
                text: cell.focused ? "󰮯" : (cell.ws && (cell.ws.urgent || cell.occupied)) ? "•" : ""
                color: (cell.focused || (cell.ws && (cell.ws.urgent || cell.occupied))) ? Theme.white : Theme.disabled
                scale: cell.focused ? 1.0 : 0.9
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }
}
