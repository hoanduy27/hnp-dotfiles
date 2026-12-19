import QtQuick
import qs
import qs.services

// internal/xwindow: "󱄞 %class:0:20:...%", padding 2, background "ignore"
Module {
    id: root
    property real size: 9
    color: Theme.ignore
    padding: 2
    function trunc(s, n) { return s.length > n ? s.slice(0, n - 3) + "..." : s; }
    BarText { size: root.size; text: "󱄞 " + root.trunc(ActiveWindow.windowClass, 20) }
}
