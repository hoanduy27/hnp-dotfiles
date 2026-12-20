import QtQuick
import Quickshell
import qs
import qs.services

// Brightness card (bar backlight module): brightness, and the blue light filter with
// its strength (services/NightLight.qml).
Column {
    id: root
    property bool shown: false
    width: 296
    spacing: 6

    CardHeader { icon: "󰃠"; title: "Display"; showSwitch: false }
    CardSlider {
        icon: "󰃞"
        value: Sys.brightnessPct / 100
        // never fully dark: 1 % minimum
        onMoved: (v) => Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"])
    }

    Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

    CardHeader {
        icon: "󰖔"
        title: "Blue light filter"
        note: NightLight.available ? (NightLight.on ? NightLight.temperature + " K" : "") : "needs gammastep"
        checked: NightLight.on
        enabled: NightLight.available
        onToggled: NightLight.setOn(!NightLight.on)
    }
    CardSlider {
        icon: "󰌵"
        enabled: NightLight.available && NightLight.on
        value: NightLight.strength / 100
        onMoved: (v) => NightLight.setStrength(Math.round(v * 100))
    }
    Text {
        visible: !NightLight.available
        width: parent.width
        leftPadding: 4
        wrapMode: Text.WordWrap
        text: "Run scripts/44-hyprland-power.sh once to install gammastep."
        color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 8
    }
}
