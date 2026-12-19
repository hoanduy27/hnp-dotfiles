//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.bar
import qs.popups

// hnp-dotfiles — Quickshell port of the polybar setup (~/.config/polybar).
// Per monitor: wallpaper + hdbar-left + hdbar-center + hdbar-bottom.
ShellRoot {
    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }
    Variants {
        model: Quickshell.screens
        LeftBar {}
    }
    Variants {
        model: Quickshell.screens
        CenterBar {}
    }
    Variants {
        model: Quickshell.screens
        BottomBar {}
    }
    MediaPopup {}
}
