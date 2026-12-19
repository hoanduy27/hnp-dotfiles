import QtQuick
import qs

Text {
    property real size: 9
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    font.family: Theme.font
    font.pointSize: size
    color: Theme.white
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
}
