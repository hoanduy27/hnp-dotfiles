import QtQuick
import Quickshell
import qs
import qs.modules
import qs.popups
import qs.services

// One settings button for what were three (configure / reload / wallpaper): click opens
// a dropdown with
//   Rice      open the Quickshell config in VS Code
//   Cook      reload the shell
//   Make up!  a new random wallpaper
IconButton {
    id: root
    icon: "󰒓"
    leftAction: () => menu.open = !menu.open

    BarPopup {
        id: menu
        target: root
        cardWidth: 230
        Column {
            x: menu.pad; y: menu.pad
            width: menu.cardWidth - menu.pad * 2
            spacing: 2
            CardRow {
                icon: "󰟪"; title: "Rice"; subtitle: "Open the config in VS Code"
                onClicked: { menu.open = false; Quickshell.execDetached(["code", Quickshell.shellDir]); }
            }
            CardRow {
                icon: "󰘗"; title: "Cook"; subtitle: "Reload the shell"
                onClicked: { menu.open = false; Quickshell.reload(true); }
            }
            CardRow {
                icon: "\uf03e"; title: "Make up!"; subtitle: "New wallpaper"
                onClicked: { menu.open = false; Wallpapers.random(); }
            }
        }
    }
}
