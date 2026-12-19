import QtQuick
import Quickshell
import qs
import qs.services

// internal/pulseaudio, use-ui-max, interval 2 (scroll step), dB label
Module {
    id: root
    property real size: 9
    property bool vertical: false
    padding: 2
    color: Audio.muted ? Theme.disabled : Theme.background
    readonly property var ramp: ["󰕿 ppp", "󰕿 pp", "󰖀 p", "󰖀 mp", "󰕾 mf", "󰕾 󰀦f", "󰕾 󰀦ff", "󰕾 󰀦fff", "󰕾 󰀦󱐋fff\uf043"]
    // config_vertical: "󰽯<dB> <ramp>", 8 text-only steps, red from step 5, muted = "󰝟"
    readonly property var vramp: ["ppp", "pp", "p", "mp", "mf", "f", "󰀦ff", "󰀦fff"]
    // polybar ramps index the raw volume percent (use-ui-max only caps the scroll range):
    // index = floor(percent * steps / 100), capped at the last step
    readonly property int level: vertical ? Math.min(7, Math.floor(Audio.percent * 8 / 100))
                                          : Math.min(8, Math.floor(Audio.percent * 9 / 100))
    readonly property string rampColor: vertical ? (level >= 5 ? "#df4545" : "")
                                      : level >= 6 ? "#df4545" : level >= 4 ? "#fffb00" : ""
    leftAction: () => Audio.toggleMute()
    rightAction: () => Quickshell.execDetached(["pavucontrol"])
    scrollUpAction: () => Audio.setVolume("+2%")
    scrollDownAction: () => Audio.setVolume("-2%")
    PolybarText {
        size: root.size
        text: root.vertical
            ? (Audio.muted ? "󰝟"
               : "󰽯" + Audio.decibels + " dB %{B#1a2e1a} %{F#ffffff} "
                 + (root.rampColor ? "%{F" + root.rampColor + "}" : "") + root.vramp[root.level] + "%{F-}")
            : Audio.muted
            ? "󰝟 %{B#1a2e1a} %{F#ffffff} a silent voice [" + Audio.decibels + " dB] "
            : (root.rampColor ? "%{F" + root.rampColor + "}" : "") + root.ramp[root.level] + "%{F-} %{B#1a2e1a} %{F#ffffff} "
              + Audio.decibels + " dB"
    }
}
