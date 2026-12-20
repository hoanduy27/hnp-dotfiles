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
    property bool vertical: false   // config_vertical: essid only, right-click wifi.sh
    color: Theme.background
    padding: 2
    readonly property var ramp: ["󰤟", "󰤢", "󰤥", "󰤨"]
    // polybar %token:min:max:suffix%: cut to max characters, then append the suffix
    function trunc(s, n) { return s.length > n ? s.slice(0, n) + "..." : s; }
    function nmtui() { Theme.popupTerm(["sh", "-c", 'NEWT_COLORS="$(cat ~/.config/nmtui/palette)" nmtui connect']); }
    leftAction: vertical ? null : () => card.open = !card.open
    middleAction: vertical ? null : () => root.nmtui()
    rightAction: vertical ? () => Quickshell.execDetached([Theme.scripts + "/wifi.sh"]) : null
    PolybarText {
        size: root.size
        text: Sys.wifiUp
            ? root.ramp[Math.min(3, Math.floor(Sys.signal / 25))] + "  " + root.trunc(Sys.ssid, 15)
              + (root.vertical ? "" : " %{F#ec9c5b}↑" + Sys.up + " %{F#74d660}↓" + Sys.down + "%{F-}")
            : "󰤮%{F#707880}  disconnected"
    }

    BarPopup {
        id: card
        target: root
        WifiCard {
            x: card.pad; y: card.pad
            shown: card.open
            onOpenTui: { card.open = false; root.nmtui(); }
        }
    }
}
