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
    property bool vertical: false   // config_vertical: "%index%" labels, active "%index% | %nwin% 󱇛"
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
            color: !root.vertical ? Theme.background
                 : cell.focused ? Theme.background
                 : (cell.ws && cell.ws.urgent) ? Theme.ignore
                 : cell.occupied ? Theme.white : Theme.ignore
            padding: 1
            leftAction: () => root.focusDesktop(cell.modelData.name)

            BarText {
                id: glyph
                size: root.size
                label: root.vertical
                      ? (cell.focused ? cell.modelData.index + " | " + (cell.ws ? cell.ws.toplevels.values.length : 0) + " 󱇛"
                                      : String(cell.modelData.index))
                      : cell.focused ? "󰮯" : (cell.ws && (cell.ws.urgent || cell.occupied)) ? "•" : "\ueefe"   // label-empty
                color: root.vertical
                      ? (cell.focused || (cell.ws && cell.ws.urgent) ? Theme.white : cell.occupied ? Theme.black : Theme.disabled)
                      : (cell.focused || (cell.ws && (cell.ws.urgent || cell.occupied))) ? Theme.white : Theme.disabled
            }
        }
    }
}
