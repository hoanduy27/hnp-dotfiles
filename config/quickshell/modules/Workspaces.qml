import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services

// internal/xworkspaces with pin-workspaces = true: this monitor's desktops
// (services/Desktops.qml: Hyprland's workspaces plus one empty slot).
Row {
    id: root
    required property var screen
    property real size: 9
    height: parent ? parent.height : 18

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var items: {
        const ws = Hyprland.workspaces.values;
        if (!root.monitor) return [];
        // %index%: the desktop's number (super + N), or its name
        return Desktops.on(root.monitor.name).map(name => ({ name: name, index: name, ws: ws.find(w => w.name === name) ?? null }));
    }
    function focusDesktop(name) { Desktops.focus(name); }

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
            leftAction: () => root.focusDesktop(cell.modelData.name)

            BarText {
                id: glyph
                size: root.size
                label: cell.focused ? "󰮯" : (cell.ws && (cell.ws.urgent || cell.occupied)) ? "•" : "\ueefe"   // label-empty
                color: (cell.focused || (cell.ws && (cell.ws.urgent || cell.occupied))) ? Theme.white : Theme.disabled
            }
        }
    }
}
