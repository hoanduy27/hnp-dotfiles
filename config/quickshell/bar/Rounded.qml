import QtQuick
import QtQuick.Effects

// picom (corner-radius = 10, no rounded-corners-exclude) rounds every polybar
// window, so modules touching a bar's ends get rounded caps. Layer surfaces are
// not rounded by Hyprland: clip the bar's contents to the same shape here.
// picom also made them 85% opaque; Hyprland blurs behind them (layerrule hnp-bar-blur).
Item {
    id: root
    anchors.fill: parent
    property real radius: 10
    opacity: 0.85           // picom inactive-opacity: bars never take focus
    // picom blurred behind the whole rounded window, transparent background included;
    // Hyprland's ignore_alpha (hnp-bar-blur) blurs only where pixels are not fully
    // transparent, so the rounded box gets an all but invisible fill
    property bool blurVeil: true
    default property alias content: inner.data

    Item {
        id: inner
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            visible: root.blurVeil
            color: Qt.rgba(0, 0, 0, 2 / 255)
        }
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
