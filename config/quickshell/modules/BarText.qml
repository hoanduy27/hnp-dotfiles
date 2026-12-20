import QtQuick
import qs

// A run of bar text, drawn the way polybar draws it: each glyph comes from the first of
// font-0/1/2 that has it (Tahoma -> Ubuntu Nerd Font -> Noto Sans CJK JP). QML's
// font.family holds one family, and Qt's own fallback then takes the Nerd Font icons
// from JetBrainsMono NL (narrower) or Nimbus Sans (a different RAM glyph). Rich text
// with a CSS font-family list makes Qt use exactly that list per glyph; white-space:pre
// keeps polybar's spaces (leading, trailing and repeated).
Text {
    id: root
    property real size: 9
    property string label: ""
    property bool italic: false

    function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    font.family: Theme.font
    font.pointSize: size
    color: Theme.white
    textFormat: Text.RichText
    text: "<span style=\"white-space:pre; " + (italic ? "font-style:italic; " : "") + "font-family:" + Theme.fontList + "\">" + esc(label) + "</span>"
    renderType: Text.NativeRendering
}
