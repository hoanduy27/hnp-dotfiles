import QtQuick
import qs
import qs.services

// cava's bars (services/Cava.qml) drawn as rounded columns.
Row {
    id: root
    property real barWidth: 2
    property real maxHeight: 12
    property color color: Theme.accent
    property real radius: barWidth / 2
    spacing: 1
    height: maxHeight

    // services/Cava.qml's levels (0..1); flat bars while nothing plays
    readonly property var values: Cava.values.length ? Cava.values : Array(Cava.bars).fill(1 / (Cava.range + 1))

    Repeater {
        model: root.values.length
        Rectangle {
            required property int index
            anchors.bottom: parent.bottom
            width: root.barWidth
            height: Math.max(root.barWidth, root.maxHeight * root.values[index])
            radius: root.radius
            color: root.color
        }
    }
}
