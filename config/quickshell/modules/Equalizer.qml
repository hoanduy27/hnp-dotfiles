import QtQuick
import qs
import qs.services

// cava.sh's bars (▁..█, one character per band) drawn as rounded columns.
Row {
    id: root
    property real barWidth: 2
    property real maxHeight: 12
    property color color: Theme.accent
    property real radius: barWidth / 2
    spacing: 1
    height: maxHeight

    readonly property string levels: "▁▂▃▄▅▆▇█"
    readonly property var values: {
        const s = (Feeds.cava || "").replace(/%\{[^}]*\}/g, "");
        const out = [];
        for (const ch of s) {
            const i = levels.indexOf(ch);
            if (i >= 0) out.push((i + 1) / levels.length);
        }
        return out.length ? out : [0.125, 0.125, 0.125, 0.125, 0.125, 0.125, 0.125];
    }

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
