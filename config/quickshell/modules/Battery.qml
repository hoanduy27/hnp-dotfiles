import QtQuick
import qs
import qs.popups
import qs.services

// internal/battery BAT0: full-at 100, low-at 20, charging animation 750 ms;
// click = the battery card (power mode, battery charging)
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
    // polybar ramp::get_by_percentage_with_borders(cap, low-at 20, full-at 100):
    // the ends get the first/last icon, the range between them spreads over the middle ones
    readonly property int rampIndex: cap <= 20 ? 0 : cap >= 100 ? ramp.length - 1
        : Math.min(ramp.length - 1, Math.floor((cap - 20) / 80 * (ramp.length - 2) + 1))
    property int frame: 0
    leftAction: () => card.open = !card.open
    color: vertical ? Theme.background : mode === "full" || mode === "charging" ? Theme.success
         : mode === "low" ? Theme.urgent : Theme.background

    Timer {
        interval: 750; repeat: true; running: root.mode === "charging"
        onTriggered: root.frame = (root.frame + 1) % root.charging.length
    }
    BarText {
        size: root.size
        color: root.vertical && root.mode === "low" ? Theme.urgent : Theme.white
        label: root.mode === "full" ? "󱈏"
            : root.mode === "charging" ? root.charging[root.frame] + " " + root.cap + "%"
            : root.mode === "low" ? "󱃌 " + root.cap + "%"
            : root.ramp[root.rampIndex] + " " + root.cap + "%"
    }

    BarPopup {
        id: card
        target: root
        BatteryCard { x: card.pad; y: card.pad; shown: card.open }
    }
}
