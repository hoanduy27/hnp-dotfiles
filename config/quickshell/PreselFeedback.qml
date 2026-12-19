import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// bspwm presel feedback: while a window has a preselection, the area the
// next window will take is filled with presel_feedback_color (bspwm default
// #f4d775, bspwmrc does not change it). State comes from presel.sh.
Scope {
    id: root
    property var presel: null      // {address, dir, ratio}

    FileView {
        id: file
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hnp-bspwm/presel.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.presel = JSON.parse(text()); } catch (e) { root.presel = null; } Hyprland.refreshToplevels(); }
        onLoadFailed: root.presel = null
    }
    // presel.* is removed (consumed / cancelled) by presel.sh and bspwmd.sh
    Timer {
        interval: 250; repeat: true; running: root.presel !== null
        onTriggered: { file.reload(); Hyprland.refreshToplevels(); }
    }

    readonly property var target: {
        if (!presel) return null;
        const t = Hyprland.toplevels.values.find(t => "0x" + t.address.replace(/^0x/, "") === presel.address);
        return t ? t.lastIpcObject : null;
    }
    // area of the target window the new window will occupy
    readonly property rect area: {
        const o = target;
        if (!o || !o.at) return Qt.rect(0, 0, 0, 0);
        const x = o.at[0], y = o.at[1], w = o.size[0], h = o.size[1], r = presel.ratio;
        switch (presel.dir) {
        case "r": return Qt.rect(x + w * r, y, w * (1 - r), h);
        case "l": return Qt.rect(x, y, w * (1 - r), h);
        case "d": return Qt.rect(x, y + h * r, w, h * (1 - r));
        default:  return Qt.rect(x, y, w, h * (1 - r));
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            readonly property var mon: Hyprland.monitorFor(modelData)
            visible: root.target !== null && root.area.width > 0 && mon !== null
                     && root.target.monitor === mon.id
                     && mon.activeWorkspace !== null && root.target.workspace.id === mon.activeWorkspace.id
            color: "transparent"
            anchors { top: true; left: true }
            exclusionMode: ExclusionMode.Ignore
            margins {
                left: Math.round(root.area.x - modelData.x)
                top: Math.round(root.area.y - modelData.y)
            }
            implicitWidth: Math.max(1, Math.round(root.area.width))
            implicitHeight: Math.max(1, Math.round(root.area.height))
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "hnp-presel"
            mask: Region {}           // never takes input
            // bspwm's feedback is an X window: picom rounds it (corner-radius 10), makes it
            // 85% opaque (inactive-opacity) and blurs behind it (layerrule hnp-presel-blur)
            Rectangle { anchors.fill: parent; color: "#f4d775"; radius: 10; opacity: 0.85 }
        }
    }
}
