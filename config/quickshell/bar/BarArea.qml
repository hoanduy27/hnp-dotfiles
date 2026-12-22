import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services

// Empty-bar actions shared by hdbar-left and hdbar-bottom:
// click-left = the window overview (as a Super tap; was show-apps.sh, rofi's window
// list), click-right = alacritty,
// scroll-up/down = previous/next desktop (wm-left.sh / wm-right.sh).
MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: (ev) => {
        if (ev.button === Qt.LeftButton)
            Overview.toggle();
        else
            Quickshell.execDetached(["alacritty"]);
    }
    onWheel: (ev) => Hyprland.dispatch("workspace " + (ev.angleDelta.y > 0 ? "m-1" : "m+1"))   // previous / next desktop in use
}
