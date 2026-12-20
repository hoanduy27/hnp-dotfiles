import QtQuick
import qs
import qs.services

// internal/xwindow: "󱄞 %class:0:20:...%", padding 2, background "ignore"
Module {
    id: root
    property real size: 9
    color: Theme.ignore
    padding: 2
    // polybar %token:min:max:suffix%: cut to max characters, then append the suffix
    function trunc(s, n) { return s.length > n ? s.slice(0, n) + "..." : s; }
    BarText { size: root.size; label: "󱄞 " + (ActiveWindow.windowClass ? root.trunc(ActiveWindow.windowClass, 20) : "\ue27e") }   // label-empty
}
