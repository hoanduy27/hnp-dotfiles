import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.modules
import qs.popups
import qs.services

// Media overview pill (top right) and its details card, per monitor.
//   pill (bottom, after the volume pill; the pair centred at 75 %): [player logo + equalizer] [Artist] [Title]  󰒮 󰐊 󰒭
//         logo, equalizer and artist on a darker segment; clicking the logo / equalizer / artist / title
//         toggles the card (as ctrl+alt+m does)
//   card: player name, cover, title, artist, position + seek bar, loop / prev / play /
//         next / shuffle, and the equalizer at the bottom. The cover and the title jump to
//         the player's window. Esc or a click outside closes it; Space plays/pauses,
//         Left/Right seek 5 s, N/P next/previous.
// On a narrow screen (services/BarLayout.qml) the wifi · bluetooth pills join this row,
// on its left.
Scope {
    id: scope
    required property var modelData
    readonly property bool compact: BarLayout.compact(modelData.name, modelData.width)
    readonly property var player: Player.player
    readonly property bool cardShown: Popups.media && Popups.mediaScreen === modelData.name
    readonly property int edge: Math.round(modelData.width * 0.05)   // mirrors hdbar-left's 5 %

    readonly property color dark: "#1a2e1a"     // logo, equalizer and artist (as volume's dB part)
    function clip(s: string, n: int): string { return s.length > n ? s.slice(0, n) + "..." : s; }

    // bottom edge: [volume] [media], centred at 75 % (halfway between the middle and the
    // right edge). mediaX: where the media pill starts inside the group
    // ending at 95 % at most, like the top-right part (a narrow screen has no room past it)
    readonly property real pillLeft: Math.round(Math.min(modelData.width * 0.75 - group.implicitWidth / 2,
                                                         modelData.width * 0.95 - group.implicitWidth))
    readonly property real mediaX: mediaPill.visible ? mediaPill.x : 0

    PanelWindow {
        id: pill
        screen: scope.modelData
        color: "transparent"
        // the whole bottom edge, sized with margins (a corner anchor would drop the exclusive
        // zone). Mapped even with no player, so the reserved strip, and the windows above
        // it, don't jump when players come and go
        anchors { bottom: true; left: true; right: true }
        margins { bottom: 1; left: scope.pillLeft
                  right: scope.modelData.width - scope.pillLeft - Math.max(1, group.implicitWidth) }
        implicitHeight: 18                 // same height as the top bars
        exclusiveZone: 18                  // + bottom margin 1 = 19 px reserved
        WlrLayershell.namespace: "hnp-bar"

      // scrolls the pills pass on (Module.qml; volume keeps its own): previous / next desktop
      BarArea { clicks: false }

      Row {
        id: group
        height: parent.height
        spacing: 6                         // like the status pills
        Item {
            width: vol.implicitWidth; height: 18
            Rounded { Volume { id: vol; size: 10 } }
        }
        Item {
          id: mediaPill
          visible: scope.player !== null
          width: row.implicitWidth; height: 18
          Rounded {
            Row {
                id: row
                height: parent.height
                // player logo + equalizer, then the artist: one darker segment (the volume
                // pill's dark green); the title on the usual teal
                Module {
                    color: scope.dark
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
                    Item { width: 2; height: 1 }
                }
                Module {
                    visible: Player.artist !== ""
                    color: scope.dark
                    padding: 2
                    leftAction: () => Popups.toggleMedia(scope.modelData.name)
                    BarText { label: scope.clip(Player.artist, 18) }
                }
                Module {
                    color: Theme.background
                    padding: 2
                    leftAction: () => Popups.toggleMedia(scope.modelData.name)
                    BarText { label: scope.clip(Player.title, 28) }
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
      }
    }

    // wifi · bluetooth, centred at the top
    StatusPills {
        modelData: scope.modelData
        compact: scope.compact
        // narrow screen: just left of volume + media, kept on the screen
        bottomLeft: Math.max(4, scope.pillLeft - 6 - (BarLayout.pillsWidth[scope.modelData.name] ?? 0))
    }

    // a click outside the card (or any other popup) closes it; the pill stays clickable
    ClickCatcher {
        screen: scope.modelData
        holes: pill.visible && Popups.media
               ? [Qt.rect(scope.pillLeft + scope.mediaX, scope.modelData.height - 1 - 18, row.implicitWidth, 18)]
               : []
    }

    PanelWindow {
        id: card
        screen: scope.modelData
        visible: scope.cardShown
        color: "transparent"
        anchors { bottom: true; left: true }
        // centred above the pill, kept on the monitor
        margins {
            bottom: 1 + 18 + 6
            left: Math.max(4, Math.min(scope.modelData.width - box.width - 4,
                                       Math.round(scope.pillLeft + scope.mediaX + row.implicitWidth / 2 - box.width / 2)))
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
