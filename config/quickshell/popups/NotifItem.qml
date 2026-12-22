import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs
import qs.services

// One notification, for the toasts and the centre: icon | app · time  ×
//                                                         summary (bold)
//                                                         body (4 lines)
//                                                         [action] [action]
// Click = its default action (then dismissed), × = dismiss, action buttons invoke.
Rectangle {
    id: root
    required property var notif
    property bool toast: false
    signal hovered(bool on)
    width: parent ? parent.width : 320
    implicitHeight: col.implicitHeight + 20
    height: implicitHeight
    radius: 12
    color: toast ? Theme.background : (m.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
    border.width: toast ? 1 : (critical ? 1 : 0)
    border.color: critical ? Theme.urgent : Qt.rgba(1, 1, 1, 0.12)
    readonly property bool critical: notif && notif.urgency === NotificationUrgency.Critical
    readonly property var buttons: notif ? notif.actions.filter(a => a.identifier !== "default" && a.text !== "") : []

    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.activate(root.notif)
        onContainsMouseChanged: root.hovered(containsMouse)
    }

    Image {
        id: ic
        x: 10; y: 12
        width: 32; height: 32
        sourceSize: Qt.size(64, 64)
        fillMode: Image.PreserveAspectFit
        source: root.notif ? Notifs.icon(root.notif) : ""
        visible: status === Image.Ready
        asynchronous: true
    }
    Column {
        id: col
        anchors { left: ic.visible ? ic.right : parent.left; leftMargin: ic.visible ? 10 : 12
                  right: parent.right; rightMargin: 10; top: parent.top; topMargin: 10 }
        spacing: 3
        Item {
            width: parent.width; height: head.implicitHeight
            Text {
                id: head
                anchors { left: parent.left; right: x.left; rightMargin: 6 }
                elide: Text.ElideRight
                text: (root.notif ? (root.notif.appName || "Notification") : "")
                      + (root.notif && Notifs.ago(root.notif) ? "  ·  " + Notifs.ago(root.notif) : "")
                color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 8
            }
            Text {
                id: x
                anchors { right: parent.right; verticalCenter: head.verticalCenter }
                text: "󰅖"
                color: xm.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.55)
                font.family: Theme.iconFont; font.pointSize: 10
                MouseArea { id: xm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.dismiss(root.notif) }
            }
        }
        Text {
            width: parent.width
            visible: text !== ""
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            text: root.notif ? root.notif.summary : ""
            color: Theme.white; font.family: Theme.fontList; font.pointSize: 10; font.bold: true
        }
        Text {
            width: parent.width
            visible: text !== ""
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
            textFormat: Text.StyledText
            text: root.notif ? root.notif.body.replace(/\n/g, "<br>") : ""
            color: Qt.rgba(1, 1, 1, 0.8); font.family: Theme.fontList; font.pointSize: 9
        }
        Row {
            visible: root.buttons.length > 0
            topPadding: 4
            spacing: 6
            Repeater {
                model: root.buttons
                Rectangle {
                    required property var modelData
                    width: Math.min(140, t.implicitWidth + 20); height: 24; radius: 6
                    color: am.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                    Text {
                        id: t
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 120); elide: Text.ElideRight
                        text: modelData.text
                        color: am.containsMouse ? "#10221f" : Theme.white
                        font.family: Theme.fontList; font.pointSize: 9
                    }
                    MouseArea {
                        id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { modelData.invoke(); if (!root.notif.resident) Notifs.dismiss(root.notif); }
                    }
                }
            }
        }
    }
}
