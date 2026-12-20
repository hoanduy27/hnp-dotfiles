import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.modules
import qs.popups
import qs.services

// Media overview pill (top right) and its details card, per monitor.
//   pill: [player logo + equalizer  Title - Artist]  󰒮 󰐊 󰒭
//         clicking the logo / equalizer / title toggles the card (as ctrl+alt+m does)
//   card: player name, cover, title, artist, position + seek bar, loop / prev / play /
//         next / shuffle, and the equalizer at the bottom. The cover and the title jump to
//         the player's window. Esc or a click outside closes it; Space plays/pauses,
//         Left/Right seek 5 s, N/P next/previous.
// Portrait monitors have no free top-right corner (their top bar spans the whole width):
// they keep cava + nowplaying in the bottom bar, and the card opens in the corner.
Scope {
    id: scope
    required property var modelData
    readonly property bool landscape: modelData.width >= modelData.height
    readonly property var player: Player.player
    readonly property bool cardShown: Popups.media && Popups.mediaScreen === modelData.name
    readonly property int edge: Math.round(modelData.width * 0.025)  // mirrors hdbar-left's 2.5 %

    function clip(s: string, n: int): string { return s.length > n ? s.slice(0, n) + "..." : s; }

    PanelWindow {
        id: pill
        screen: scope.modelData
        visible: scope.landscape && scope.player !== null
        color: "transparent"
        anchors { top: true; right: true }
        margins { top: 1; right: scope.edge }
        implicitWidth: row.implicitWidth
        implicitHeight: 18                 // same height as the top bars
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "hnp-bar"

        Rounded {
            Row {
                id: row
                height: parent.height
                Module {
                    color: Theme.background
                    padding: 2
                    leftAction: () => Popups.toggleMedia(scope.modelData.name)
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12; height: 12
                        sourceSize: Qt.size(24, 24)
                        source: Player.appIcon()
                        visible: source != ""
                    }
                    Item { width: 4; height: 1 }
                    Equalizer {
                        anchors.verticalCenter: parent.verticalCenter
                        maxHeight: 11
                    }
                    Item { width: 6; height: 1 }
                    BarText { label: scope.clip(Player.title + " - " + Player.artist, 32) }
                }
                Module {
                    color: Theme.background
                    padding: 1
                    leftAction: () => scope.player && scope.player.previous()
                    BarText { label: "󰒮" }
                }
                Module {
                    color: Theme.background
                    padding: 1
                    leftAction: () => scope.player && scope.player.togglePlaying()
                    BarText { label: scope.player && scope.player.isPlaying ? "󰏤" : "󰐊" }
                }
                Module {
                    color: Theme.background
                    padding: 2
                    leftAction: () => scope.player && scope.player.next()
                    BarText { label: "󰒭" }
                }
            }
        }
    }

    // wifi · bluetooth · volume pills, just left of the media pill (or in its place when
    // no player runs)
    StatusPills {
        modelData: scope.modelData
        visible: scope.landscape
        rightMargin: scope.edge + (pill.visible ? pill.implicitWidth + 12 : 0)
    }

    // a click outside the card (or any other popup) closes it; the pill stays clickable
    ClickCatcher {
        screen: scope.modelData
        holes: pill.visible && Popups.media
               ? [Qt.rect(width - scope.edge - pill.implicitWidth, 1, pill.implicitWidth, pill.implicitHeight)]
               : []
    }

    PanelWindow {
        id: card
        screen: scope.modelData
        visible: scope.cardShown
        color: "transparent"
        anchors { top: true; right: true }
        // centred under the pill, kept on the monitor
        margins {
            top: 1 + 18 + 6
            right: pill.visible
                   ? Math.max(4, scope.edge + Math.round((pill.implicitWidth - box.width) / 2))
                   : scope.edge
        }
        implicitWidth: box.width
        implicitHeight: box.height
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hnp-media-popup"
        // OnDemand, not Exclusive: a layer with exclusive keyboard focus makes Hyprland send
        // pointer input only to it, so a click outside never reached anything to close it.
        // Constant, so the surface already asks for it when it maps (Hyprland then focuses it,
        // and Esc / Space / arrows work at once)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        HyprlandFocusGrab {
            windows: [card, pill]
            active: scope.cardShown
            onCleared: Popups.media = false
        }

        MediaCard {
            id: box
            player: scope.player
            focus: true
            Keys.onPressed: (ev) => {
                const p = scope.player;
                switch (ev.key) {
                case Qt.Key_Escape: Popups.media = false; break;
                case Qt.Key_Space: if (p) p.togglePlaying(); break;
                case Qt.Key_Left: if (p && p.canSeek) p.seek(-5); break;
                case Qt.Key_Right: if (p && p.canSeek) p.seek(5); break;
                case Qt.Key_N: if (p) p.next(); break;
                case Qt.Key_P: if (p) p.previous(); break;
                default: return;
                }
                ev.accepted = true;
            }
        }
    }
}
