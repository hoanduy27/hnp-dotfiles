pragma Singleton
import QtQuick
import Quickshell

// Colours, fonts and paths copied from ~/.config/polybar/config [colors].
// NB: polybar and Qt both read 8-digit colours as #AARRGGBB.
Singleton {
    readonly property color background: "#88005550"
    readonly property color backgroundSecondary: "#b9addb"
    readonly property color foreground: "#c5c8c6"
    readonly property color primary: "#F0C674"
    readonly property color secondary: "#8ABEB7"
    readonly property color alert: "#A54242"
    readonly property color disabled: "#878787"
    readonly property color urgent: "#df4545"
    readonly property color success: "#00a759"
    readonly property color warning: "#fffb00"
    readonly property color black: "#000000"
    readonly property color white: "#ffffff"
    readonly property color ignore: "#55555599"
    readonly property color artistBg: "#cfd8ff"
    readonly property color accent: "#7AE2CF"     // bspwm focused border

    readonly property string font: "Tahoma"
    // polybar font-0/1/2 as a CSS family list for BarText (see modules/BarText.qml)
    readonly property string fontList: "Tahoma, 'Ubuntu Nerd Font', 'Noto Sans CJK JP'"
    readonly property string iconFont: "Ubuntu Nerd Font"

    // polybar "padding = N" is N spaces of font-0
    readonly property real padUnit: 4

    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: Quickshell.shellDir + "/scripts"
    readonly property string hyprScripts: home + "/.config/hypr/scripts"

    // `alacritty --class polybar-popup -e ...` (floating, sticky 1080x640+420+250)
    // Command line for a helper that runs as long as the shell (a Process that stays up):
    // the kernel sends it SIGTERM when Quickshell exits, crashes or restarts. A reload stops
    // Processes itself, but a whole new qs left them running (two gammasteps, old sysinfo /
    // volume loops).
    function daemon(cmd) { return ["setpriv", "--pdeathsig", "TERM"].concat(cmd); }

    function popupTerm(args, title) {     // title is optional
        // an optional title marks the window (initialTitle) for services/Popups.qml
        Quickshell.execDetached(["alacritty", "--class", "polybar-popup"]
            .concat(title ? ["--title", title] : []).concat(["-e"]).concat(args));
    }
    function sh(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }
}
