import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs
import qs.popups
import qs.services

// Notification toasts, top left of the focused monitor, under the bell (left bar, 5 %) (newest on top,
// at most 4). Each goes after its timeout (the app's, else 6 s; hovering holds it);
// critical ones stay until dismissed. They stay in the centre (bell) until dismissed.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        readonly property bool here: Hyprland.focusedMonitor !== null && Hyprland.focusedMonitor.name === modelData.name
        visible: here && Notifs.toasts.length > 0
        color: "transparent"
        anchors { top: true; left: true }
        margins { top: 1 + 18 + 6; left: Math.round(modelData.width * 0.05) }
        implicitWidth: 340
        implicitHeight: Math.max(1, list.implicitHeight)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hnp-notifications"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: list }

        Column {
            id: list
            width: parent.width
            spacing: 8
            Repeater {
                model: Notifs.toasts
                NotifItem {
                    id: item
                    required property var modelData
                    notif: modelData
                    toast: true
                    opacity: 0.92
                    Timer {
                        id: life
                        interval: item.modelData.expireTimeout > 0 ? item.modelData.expireTimeout * 1000 : 6000
                        running: item.modelData.urgency !== NotificationUrgency.Critical
                        onTriggered: {
                            Notifs.dropToast(item.modelData);
                            if (item.modelData.transient) item.modelData.expire();
                        }
                    }
                    onHovered: on => { if (on) life.stop(); else if (item.modelData.urgency !== NotificationUrgency.Critical) life.restart(); }
                }
            }
        }
    }
}
