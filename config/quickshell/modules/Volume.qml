import QtQuick
import Quickshell
import qs
import qs.popups
import qs.services

// internal/pulseaudio, use-ui-max, interval 2 (scroll step), dB label
Module {
    id: root
    property real size: 9
    property bool vertical: false
    property bool popupAbove: true  // the card opens upwards (bottom bar) or downwards (top)
    padding: vertical ? 2 : 0     // horizontal: the end padding is drawn below, see the tail
    // vertical: one block. horizontal: a meter over 0..Audio.max (150 %): teal up to the
    // volume, or to the 100 % mark and then orange past it; grey when muted; the dB
    // segment's dark green after it
    color: !vertical ? "transparent" : Audio.muted ? Theme.disabled : Theme.background
    readonly property real fill: Math.max(0, Math.min(1, Audio.percent / Audio.max))
    readonly property real normal: Math.min(fill, 100 / Audio.max)     // the part up to 100 %
    readonly property color track: "#1a2e1a"
    readonly property color boost: "#99d9822b"
    readonly property var ramp: ["󰕿 ppp", "󰕿 pp", "󰖀 p", "󰖀 mp", "󰕾 mf", "󰕾 󰀦f", "󰕾 󰀦ff", "󰕾 󰀦fff", "󰕾 󰀦󱐋fff\uf043"]
    // config_vertical: "󰽯<dB> <ramp>", 8 text-only steps, red from step 5, muted = "󰝟"
    readonly property var vramp: ["ppp", "pp", "p", "mp", "mf", "f", "󰀦ff", "󰀦fff"]
    // polybar ramps index the raw volume percent (use-ui-max only caps the scroll range):
    // index = floor(percent * steps / 100), capped at the last step
    readonly property int level: vertical ? Math.min(7, Math.floor(Audio.percent * 8 / 100))
                                          : Math.min(8, Math.floor(Audio.percent * 9 / 100))
    readonly property string rampColor: vertical ? (level >= 5 ? "#df4545" : "")
                                      : level >= 6 ? "#df4545" : level >= 4 ? "#fffb00" : ""
    // click = the sound card (popups/VolumeCard.qml), right-click = mute, middle = pavucontrol
    leftAction: () => card.open = !card.open
    rightAction: () => Audio.toggleMute()
    middleAction: () => Quickshell.execDetached(["pavucontrol"])
    scrollUpAction: () => Audio.setVolume("2%+")
    scrollDownAction: () => Audio.setVolume("2%-")
    Item { visible: !root.vertical; width: 2 * Theme.padUnit; height: 1 }
    PolybarText {
        size: root.size
        text: root.vertical
            ? (Audio.muted ? "󰝟"
               : "󰽯" + Audio.decibels + " dB %{B#1a2e1a} %{F#ffffff} "
                 + (root.rampColor ? "%{F" + root.rampColor + "}" : "") + root.vramp[root.level] + "%{F-}")
            : Audio.muted
            ? "󰝟  %{F#ffffff} a silent voice [" + Audio.decibels + " dB] "
            : (root.rampColor ? "%{F" + root.rampColor + "}" : "") + root.ramp[root.level] + "%{F-}  %{F#ffffff} "
              + Audio.decibels + " dB"
    }
    Item { visible: !root.vertical; width: 2 * Theme.padUnit; height: 1 }
    // the meter, under the text (negative z draws below the module's own row)
    Rectangle {
        parent: root; z: -1; visible: !root.vertical
        width: Math.round(root.width * root.normal); height: root.height
        color: Audio.muted ? Theme.disabled : Theme.background
    }
    Rectangle {     // past 100 %
        parent: root; z: -1; visible: !root.vertical && root.fill > root.normal
        x: Math.round(root.width * root.normal); width: Math.round(root.width * root.fill) - x; height: root.height
        color: Audio.muted ? Theme.disabled : root.boost
    }
    Rectangle {
        parent: root; z: -1; visible: !root.vertical
        x: Math.round(root.width * root.fill); width: root.width - x; height: root.height
        color: root.track
    }

    BarPopup {
        id: card
        target: root
        above: root.popupAbove
        cardWidth: 420
        VolumeCard {
            x: card.pad; y: card.pad
            shown: card.open
            onOpenPavucontrol: { card.open = false; Quickshell.execDetached(["pavucontrol"]); }
        }
    }
}
