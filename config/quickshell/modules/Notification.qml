import QtQuick
import qs
import qs.services

Module {
    id: root
    property real size: 9
    color: Theme.background
    padding: 2
    leftAction: () => { Feeds.run("notification.sh", ["--history"]); Feeds.refreshNotification(); }
    middleAction: () => { Feeds.run("notification.sh", ["--toggle-pause"]); Feeds.refreshNotification(); }
    rightAction: () => { Feeds.run("notification.sh", ["--close-all"]); Feeds.refreshNotification(); }
    PolybarText { size: root.size; text: Feeds.notification }
}
