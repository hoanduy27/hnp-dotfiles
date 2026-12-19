import QtQuick
import Quickshell
import qs
import qs.services

// internal/backlight: "<ramp> / <bar>", scroll changes brightness by 10 %
Module {
    id: root
    property real size: 10
    color: Theme.ignore
    readonly property var ramp: ["󰃜", "󰃛", "󰃚", "󰃝", "󰃞", "󰃟", "󰃠"]
    readonly property int pct: Sys.brightnessPct
    readonly property int filled: Math.round(pct * 4 / 100)
    scrollUpAction: () => Quickshell.execDetached(["brightnessctl", "set", "+10%"])
    scrollDownAction: () => Quickshell.execDetached(["brightnessctl", "set", "10%-"])
    BarText {
        size: root.size
        text: root.ramp[Math.min(6, Math.floor(root.pct * 7 / 101))] + " / "
              + "󰌵".repeat(root.filled) + "󰌶".repeat(4 - root.filled)
    }
}
