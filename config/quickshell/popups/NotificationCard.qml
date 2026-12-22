import QtQuick
import Quickshell
import qs
import qs.services

// Notification centre (bar bell): everything not yet dismissed, newest first.
// The switch is notifications on / off (off = Do Not Disturb: no toasts, except
// critical ones; they still land here). Clear all at the bottom.
Column {
    id: root
    property bool shown: false
    width: 320
    spacing: 8

    CardHeader {
        icon: Notifs.dnd ? "󰂛" : "󰂚"
        title: "Notifications"
        note: Notifs.dnd ? "do not disturb" : (Notifs.count ? Notifs.count + "" : "")
        checked: !Notifs.dnd
        onToggled: Notifs.setDnd(!Notifs.dnd)
    }
    Text {
        visible: Notifs.count === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 14; bottomPadding: 14
        text: "No notifications"
        color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 9
    }
    Flickable {
        visible: Notifs.count > 0
        width: parent.width
        height: Math.min(items.implicitHeight, 460)
        contentHeight: items.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: items
            width: parent.width
            spacing: 6
            Repeater {
                model: root.shown ? Notifs.list : []
                NotifItem { required property var modelData; notif: modelData }
            }
        }
    }
    CardFooter {
        visible: Notifs.count > 0
        label: "Clear all"
        onClicked: Notifs.clearAll()
    }
}
