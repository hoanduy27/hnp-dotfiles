pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Blue light filter for the brightness card: gammastep holding a fixed colour
// temperature (Wayland gamma ramps last only while it runs). strength 0..100 maps
// 6500 K (none) .. 2500 K. On/strength persist in ~/.local/state/hnp/nightlight.
Singleton {
    id: root
    property bool on: false
    property int strength: 50
    property bool available: false
    readonly property int temperature: Math.round(6500 - root.strength / 100 * 4000)

    function setOn(v: bool): void { root.on = v; root.save(); apply.restart(); }
    function setStrength(v: int): void { root.strength = Math.max(0, Math.min(100, v)); root.save(); apply.restart(); }
    function save(): void { state.setText(JSON.stringify({ on: root.on, strength: root.strength })); }

    FileView {
        id: state
        path: Quickshell.env("HOME") + "/.local/state/hnp/nightlight"
        blockLoading: true
        atomicWrites: true
        Component.onCompleted: {
            try { const s = JSON.parse(text()); root.on = !!s.on; root.strength = s.strength ?? 50; } catch (e) {}
            apply.restart();
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "mkdir -p ~/.local/state/hnp; command -v gammastep"]
        onExited: (code) => { root.available = code === 0; apply.restart(); }
    }
    // dragging the slider restarts gammastep at most every 150 ms. The new one waits until
    // no other gammastep runs: Hyprland (0.53) refuses a second gamma client for a screen and
    // then keeps that refusal for good, so one overlap leaves night light dead until
    // Hyprland restarts.
    Timer {
        id: apply
        interval: 150
        onTriggered: {
            gs.running = false;
            gs.command = Theme.daemon(["sh", "-c",
                'while pgrep -x gammastep >/dev/null; do sleep 0.05; done; exec gammastep -m wayland -P -O "$1"',
                "sh", String(root.temperature)]);
            gs.running = root.on && root.available;
        }
    }
    Process { id: gs }
}
