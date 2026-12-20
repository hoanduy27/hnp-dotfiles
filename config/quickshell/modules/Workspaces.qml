import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs

// internal/xworkspaces with pin-workspaces = true: this monitor's desktops in bspwm
// order. The order (creation order, one empty desktop per monitor as
// dynamic-desktops.sh keeps it) comes from hypr/scripts/desktops.sh.
Row {
    id: root
    required property var screen
    property real size: 9
    property bool vertical: false   // config_vertical: "%index%" labels, active "%index% | %nwin% 󱇛"
    height: parent ? parent.height : 18

    readonly property var monitor: Hyprland.monitorFor(screen)
    property var order: []          // [{monitor, name}] in `bspc query -D` order

    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hnp-bspwm/desktops.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.order = JSON.parse(text()); } catch (e) {} }
    }

    readonly property var items: {
        const ws = Hyprland.workspaces.values;
        const out = [];
        root.order.forEach((d, i) => {
            if (!root.monitor || d.monitor !== root.monitor.name) return;
            // %index%: position in the global order, as ^N in ws-nth.sh
            out.push({ name: d.name, index: i + 1, ws: ws.find(w => w.name === d.name) ?? null });
        });
        return out;
    }
    function focusDesktop(name) {
        // desktops.sh makes a desktop Hyprland has not created yet on its own monitor
        Quickshell.execDetached([Theme.hyprScripts + "/desktops.sh", "focus", name]);
    }

    Repeater {
        model: root.items
        Module {
            id: cell
            required property var modelData
            readonly property var ws: modelData.ws
            readonly property bool focused: ws !== null && root.monitor !== null && root.monitor.activeWorkspace === ws
            readonly property bool occupied: ws !== null && ws.toplevels.values.length > 0
            color: !root.vertical ? Theme.background
                 : cell.focused ? Theme.background
                 : (cell.ws && cell.ws.urgent) ? Theme.ignore
                 : cell.occupied ? Theme.white : Theme.ignore
            padding: 1
            leftAction: () => root.focusDesktop(cell.modelData.name)

            BarText {
                id: glyph
                size: root.size
                text: root.vertical
                      ? (cell.focused ? cell.modelData.index + " | " + (cell.ws ? cell.ws.toplevels.values.length : 0) + " 󱇛"
                                      : String(cell.modelData.index))
                      : cell.focused ? "󰮯" : (cell.ws && (cell.ws.urgent || cell.occupied)) ? "•" : "\ueefe"   // label-empty
                color: root.vertical
                      ? (cell.focused || (cell.ws && cell.ws.urgent) ? Theme.white : cell.occupied ? Theme.black : Theme.disabled)
                      : (cell.focused || (cell.ws && (cell.ws.urgent || cell.occupied))) ? Theme.white : Theme.disabled
                scale: cell.focused ? 1.0 : 0.9
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }
}
