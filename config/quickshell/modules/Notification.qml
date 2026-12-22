import QtQuick
import qs
import qs.popups
import qs.services

// Bell (left bar): "󰂜" none, red "󰂞 n" unread, "󰂛 muted" with Do Not Disturb.
// Click = the notification centre, middle-click = Do Not Disturb, right-click = clear all.
// Notifications come from services/Notifs.qml (Quickshell is the daemon, not dunst).
Module {
    id: root
    property real size: 9
    color: Theme.background
    padding: 2
    leftAction: () => card.open = !card.open
    middleAction: () => Notifs.setDnd(!Notifs.dnd)
    rightAction: () => Notifs.clearAll()
    PolybarText {
        size: root.size
        text: Notifs.dnd ? "󰂛 muted" : Notifs.count > 0 ? "%{F#df4545}󰂞 " + Notifs.count + "%{F-}" : "󰂜"
    }

    BarPopup {
        id: card
        target: root
        cardWidth: 344
        NotificationCard { x: card.pad; y: card.pad; shown: card.open }
    }
}
