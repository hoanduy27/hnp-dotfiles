import QtQuick
import QtQuick.Effects

// picom (corner-radius = 10, no rounded-corners-exclude) rounds every polybar
// window, so modules touching a bar's ends get rounded caps. Layer surfaces are
// not rounded by Hyprland: clip the bar's contents to the same shape here.
// picom also made them 85% opaque. No blur behind the bars: they are only dimmed
// by their own translucent colours.
Item {
    id: root
    anchors.fill: parent
    property real radius: 10
    opacity: 0.85           // picom inactive-opacity: bars never take focus
    default property alias content: inner.data

    Item {
        id: inner
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2, width / 2)
        visible: false
        layer.enabled: true
    }
}
