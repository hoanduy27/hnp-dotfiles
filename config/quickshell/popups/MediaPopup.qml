import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs
import qs.services

// Now-playing control popup (ctrl+alt+m, middle-click on cava/nowplaying).
// Same 3x3 grid as the rofi version (media-popup.sh + media-popup-backend.sh):
//   artist     cava (+app icon)   title (+cover art)
//   ◀◀ (-5s)   00:42 ━━━──── 03:10  ▶▶ (+5s)
//   󰒮          󰏤 / 󰐊               󰒭
// Arrow keys / mouse to select, Enter / click to activate, Esc or a click
// outside to close. Artist and title raise the playing app (MPRIS Raise).
// Natively rendered, so it updates live without the xdotool "tick" loop.
PanelWindow {
    id: root

    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
    }
    property int selected: 0
    property bool shown: Popups.media

    visible: shown || fade.running
    color: "transparent"
    implicitWidth: 675
    implicitHeight: card.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hnp-media-popup"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onShownChanged: if (shown) selected = 0

    HyprlandFocusGrab {
        windows: [root]
        active: root.shown
        onCleared: Popups.media = false
    }

    Timer {   // keep the position / progress bar moving
        interval: 500; repeat: true
        running: root.shown && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    function fmt(s) {
        s = Math.max(0, Math.floor(s || 0));
        return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0");
    }
    function progress() {
        const p = player;
        if (!p) return "";
        const pos = p.position, len = p.length;
        if (!p.lengthSupported || !(len > 0)) return fmt(pos);
        const filled = Math.max(0, Math.min(10, Math.floor(pos * 10 / len)));
        return fmt(pos) + " " + "━".repeat(filled) + "─".repeat(10 - filled) + " " + fmt(len);
    }
    function appIcon() {
        if (!player) return "";
        const de = player.desktopEntry;
        DesktopEntries.applications.values;
        const entry = de ? DesktopEntries.byId(de) : null;
        const name = entry && entry.icon ? entry.icon : (de || player.identity.toLowerCase());
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true);
    }

    // grid cells in row-major order; action "" = not selectable
    readonly property var cells: player === null ? [] : [
        { text: "<b>" + esc(player.trackArtist || "Unknown Artist") + "</b>", action: "focus", icon: "" },
        { text: Feeds.cava || "·······", action: "focus", icon: appIcon() },
        { text: esc(player.trackTitle || "Unknown Title"), action: "focus", icon: player.trackArtUrl },
        { text: "◀◀ (-5s)", action: "seekback", icon: "" },
        { text: progress(), action: "", icon: "" },
        { text: "▶▶ (+5s)", action: "seekfwd", icon: "" },
        { text: "󰒮", action: "previous", icon: "" },
        { text: player.isPlaying ? "󰏤" : "󰐊", action: "toggle", icon: "" },
        { text: "󰒭", action: "next", icon: "" },
    ]
    function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }

    function activate(i) {
        const c = cells[i];
        if (!c || !c.action || !player) return;
        switch (c.action) {
        case "focus": if (player.canRaise) player.raise(); Popups.media = false; break;
        case "previous": player.previous(); break;
        case "toggle": player.togglePlaying(); break;
        case "next": player.next(); break;
        case "seekback": player.seek(-5); break;
        case "seekfwd": player.seek(5); break;
        }
    }
    function move(dx, dy) {
        let i = selected;
        for (let n = 0; n < 9; n++) {
            const col = (i % 3 + dx + 3) % 3, row = (Math.floor(i / 3) + dy + 3) % 3;
            i = row * 3 + col;
            if (cells[i] && cells[i].action) { selected = i; return; }
        }
    }

    Rectangle {
        id: card
        width: parent.width
        implicitHeight: root.player === null ? 44 : grid.implicitHeight + 8
        radius: 12
        color: "#1f2335"            // simple-tokyonight bg1
        border.width: 1
        border.color: "#414868"     // bg3
        focus: true

        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.94
        Behavior on opacity { NumberAnimation { id: fade; duration: 160; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

        Keys.onPressed: (ev) => {
            switch (ev.key) {
            case Qt.Key_Escape: Popups.media = false; break;
            case Qt.Key_Left: root.move(-1, 0); break;
            case Qt.Key_Right: root.move(1, 0); break;
            case Qt.Key_Up: root.move(0, -1); break;
            case Qt.Key_Down: root.move(0, 1); break;
            case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: root.activate(root.selected); break;
            default: return;
            }
            ev.accepted = true;
        }

        Text {
            visible: root.player === null
            anchors.centerIn: parent
            text: "No media player running"
            color: "#c0caf5"
            font.pointSize: 11
        }

        Grid {
            id: grid
            visible: root.player !== null
            anchors.centerIn: parent
            columns: 3
            Repeater {
                model: root.cells
                Rectangle {
                    id: cell
                    required property var modelData
                    required property int index
                    width: (card.width - 8) / 3
                    height: 36
                    radius: 6
                    color: root.selected === index && modelData.action ? "#7AE2CF" : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 2
                        Image {
                            visible: cell.modelData.icon !== ""
                            source: cell.modelData.icon
                            width: 28; height: 28
                            sourceSize: Qt.size(56, 56)
                            fillMode: Image.PreserveAspectCrop
                            anchors.verticalCenter: parent.verticalCenter
                            asynchronous: true
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, cell.width - 44)
                            elide: Text.ElideRight
                            text: cell.modelData.text
                            textFormat: Text.StyledText
                            color: root.selected === cell.index && cell.modelData.action ? "#1a1b26" : "#c0caf5"
                            font.family: "Ubuntu Nerd Font"
                            font.pointSize: 11
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: cell.modelData.action !== ""
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onEntered: root.selected = cell.index
                        onClicked: root.activate(cell.index)
                    }
                }
            }
        }
    }
}
