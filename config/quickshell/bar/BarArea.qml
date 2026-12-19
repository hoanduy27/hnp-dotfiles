import QtQuick
import Quickshell
import qs

// Empty-bar actions shared by hdbar-left and hdbar-bottom:
// click-left = show-apps.sh (rofi window list), click-right = alacritty,
// scroll-up/down = previous/next desktop (wm-left.sh / wm-right.sh).
MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: (ev) => {
        if (ev.button === Qt.LeftButton)
            Quickshell.execDetached(["rofi", "-show", "window", "-show-icons",
                                     "-theme", Theme.home + "/.config/hypr/rofi/show-apps.rasi"]);
        else
            Quickshell.execDetached(["alacritty"]);
    }
    onWheel: (ev) => Quickshell.execDetached([Theme.hyprScripts + "/ws-cycle.sh", ev.angleDelta.y > 0 ? "prev" : "next"])
}
