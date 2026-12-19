import QtQuick
import qs
import qs.services

// internal/battery BAT0: full-at 100, low-at 20, charging animation 750 ms
Module {
    id: root
    property real size: 10
    property bool vertical: false   // config_vertical: teal background, red text when low
    padding: 2
    readonly property int cap: Sys.batCap
    readonly property string mode: (Sys.batStatus === "Full" || cap >= 100) ? "full"
        : Sys.batStatus === "Charging" ? "charging"
        : cap <= 20 ? "low" : "discharging"
    readonly property var charging: ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
    readonly property var ramp: ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    property int frame: 0
    color: vertical ? Theme.background : mode === "full" || mode === "charging" ? Theme.success
         : mode === "low" ? Theme.urgent : Theme.background

    Timer {
        interval: 750; repeat: true; running: root.mode === "charging"
        onTriggered: root.frame = (root.frame + 1) % root.charging.length
    }
    BarText {
        size: root.size
        color: root.vertical && root.mode === "low" ? Theme.urgent : Theme.white
        text: root.mode === "full" ? "󱈏"
            : root.mode === "charging" ? root.charging[root.frame] + " " + root.cap + "%"
            : root.mode === "low" ? "󱃌 " + root.cap + "%"
            : root.ramp[Math.min(9, Math.floor(root.cap / 10))] + " " + root.cap + "%"
    }
}
