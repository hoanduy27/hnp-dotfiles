import QtQuick
import Quickshell
import qs
import qs.popups
import qs.services

// internal/network (wlp0s20f3); click = the wifi card (popups/WifiCard.qml),
// middle-click = nmtui in the popup terminal
Module {
    id: root
    property real size: 10
    property bool popupAbove: false // the card opens upwards (bottom of a narrow screen)
    color: Theme.background
    padding: 2
    readonly property var ramp: ["󰤟", "󰤢", "󰤥", "󰤨"]
    // polybar %token:min:max:suffix%: cut to max characters, then append the suffix
    function trunc(s, n) { return s.length > n ? s.slice(0, n) + "..." : s; }
    function nmtui() { Theme.popupTerm(["sh", "-c", 'NEWT_COLORS="$(cat ~/.config/nmtui/palette)" nmtui connect']); }
    leftAction: () => card.open = !card.open
    middleAction: () => root.nmtui()
    PolybarText {
        size: root.size
        text: Sys.wifiUp
            ? root.ramp[Math.min(3, Math.floor(Sys.signal / 25))] + "  " + root.trunc(Sys.ssid, 15)
              + " %{F#ec9c5b}↑" + Sys.up + " %{F#74d660}↓" + Sys.down + "%{F-}"
            : "󰤮%{F#707880}  disconnected"
    }

    BarPopup {
        id: card
        target: root
        above: root.popupAbove
        WifiCard {
            x: card.pad; y: card.pad
            shown: card.open
            onOpenTui: { card.open = false; root.nmtui(); }
        }
    }
}
