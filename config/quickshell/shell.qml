//@ pragma UseQApplication
//@ pragma IconTheme Yaru-dark
import QtQuick
import Quickshell
import qs.bar
import qs.popups

// hnp-dotfiles — Quickshell port of the polybar setup (~/.config/polybar).
// Per monitor: wallpaper + hdbar-left + hdbar-center + status pills + media pill
// (portrait: the config_vertical bars), plus the plank replacement dock.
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
    // portrait monitors (config_vertical)
    Variants {
        model: Quickshell.screens
        VTopBar {}
    }
    Variants {
        model: Quickshell.screens
        VBottomBar {}
    }
    PreselFeedback {}
    SnapPreview {}            // edge snap of floating windows (hypr/scripts/snap.sh)
    Dock {}
    // Windows-style alt + tab switcher (focused monitor)
    Switcher {}
    Toasts {}                          // notification toasts (services/Notifs.qml is the daemon)
    // window overview (tap super, super + tab)
    Variants {
        model: Quickshell.screens
        Overview {}
    }
    // media overview pill (top right) + details card
    Variants {
        model: Quickshell.screens
        MediaPill {}
    }
}
