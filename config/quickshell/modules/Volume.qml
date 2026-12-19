import QtQuick
import Quickshell
import qs
import qs.services

// internal/pulseaudio, use-ui-max, interval 2 (scroll step), dB label
Module {
    id: root
    property real size: 9
    padding: 2
    color: Audio.muted ? Theme.disabled : Theme.background
    readonly property var ramp: ["󰕿 ppp", "󰕿 pp", "󰖀 p", "󰖀 mp", "󰕾 mf", "󰕾 󰀦f", "󰕾 󰀦ff", "󰕾 󰀦fff", "󰕾 󰀦󱐋fff"]
    readonly property int level: Math.min(8, Math.floor(Audio.percent * 9 / 153))
    readonly property string rampColor: level >= 6 ? "#df4545" : level >= 4 ? "#fffb00" : ""
    leftAction: () => Audio.toggleMute()
    rightAction: () => Quickshell.execDetached(["pavucontrol"])
    scrollUpAction: () => Audio.setVolume("+2%")
    scrollDownAction: () => Audio.setVolume("-2%")
    PolybarText {
        size: root.size
        text: Audio.muted
            ? "󰝟 %{B#1a2e1a} %{F#ffffff} a silent voice [" + Audio.decibels + " dB] "
            : (root.rampColor ? "%{F" + root.rampColor + "}" : "") + root.ramp[root.level] + "%{F-} %{B#1a2e1a} %{F#ffffff} "
              + Audio.decibels + " dB"
    }
}
