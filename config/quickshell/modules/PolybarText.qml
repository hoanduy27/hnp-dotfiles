import QtQuick
import qs

// Renders a string containing polybar format tags (%{F#rrggbb} %{F-}
// %{B#rrggbb} %{B-}) so the bar scripts can be reused unchanged. Not polybar: %{I+} ... %{I-}
// sets italic.
Row {
    id: root
    property string text: ""
    property color fg: Theme.white
    property real size: 9

    height: parent ? parent.height : 18

    function parse(s) {
        const out = [];
        let fg = "", bg = "transparent", it = false, last = 0, m;
        const re = /%\{([^}]*)\}/g;
        while ((m = re.exec(s)) !== null) {
            if (m.index > last) out.push({ t: s.slice(last, m.index), fg: fg, bg: bg, it: it });
            const tag = m[1];
            if (tag[0] === "F") fg = tag === "F-" ? "" : tag.slice(1);
            else if (tag[0] === "I") it = tag === "I+";
            else if (tag[0] === "B") bg = tag === "B-" ? "transparent" : tag.slice(1);
            last = re.lastIndex;
        }
        if (last < s.length) out.push({ t: s.slice(last), fg: fg, bg: bg, it: it });
        return out;
    }

    Repeater {
        model: root.parse(root.text)
        Rectangle {
            required property var modelData
            height: root.height
            width: seg.implicitWidth
            color: modelData.bg
            BarText {
                id: seg
                size: root.size
                label: modelData.t
                italic: modelData.it
                color: modelData.fg !== "" ? modelData.fg : root.fg
            }
        }
    }
}
