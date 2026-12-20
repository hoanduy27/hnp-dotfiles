import QtQuick
import Quickshell
import qs
import qs.popups
import qs.services

// internal/backlight: "<ramp> / <bar>", scroll changes brightness by 10 %;
// click = the brightness card (brightness, blue light filter)
Module {
    id: root
    property real size: 10
    color: Theme.ignore
    readonly property var ramp: ["󰃜", "󰃛", "󰃚", "󰃝", "󰃞", "󰃟", "󰃠"]
    readonly property int pct: Sys.brightnessPct
    // polybar: bar-width 4 minus one cell for the (empty) bar-indicator; fill rounds half up;
    // ramp index = floor(pct * 7 / 100), capped at the last icon
    readonly property int cells: 3
    readonly property int filled: Math.min(cells, Math.floor(pct * cells / 100 + 0.5))
    leftAction: () => card.open = !card.open
    scrollUpAction: () => Quickshell.execDetached(["brightnessctl", "set", "+10%"])
    scrollDownAction: () => Quickshell.execDetached(["brightnessctl", "set", "10%-"])
    BarText {
        size: root.size
        label: root.ramp[Math.min(6, Math.floor(root.pct * 7 / 100))] + " / "
              + "󰌵".repeat(root.filled) + "󰌶".repeat(root.cells - root.filled)
    }

    BarPopup {
        id: card
        target: root
        BrightnessCard { x: card.pad; y: card.pad; shown: card.open }
    }
}
