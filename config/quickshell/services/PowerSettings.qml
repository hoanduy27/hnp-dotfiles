pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Battery card state (popups/BatteryCard.qml), modelled on GNOME Settings' Power panel:
//   power mode    TLP's PLATFORM_PROFILE_ON_AC / _ON_BAT (one each for plugged in / on
//                 battery): low-power / balanced / performance
//   battery charging  "Maximize Charge" or "Preserve Battery Health": UPower's
//                 EnableChargeThreshold, exactly what GNOME calls (no password); plus where
//                 charging stops (GNOME has no such choice; UPower reads it from udev's
//                 CHARGE_LIMIT, default 75,80)
// Writing the TLP config and the limit needs root: /usr/local/sbin/hnp-power through
// sudo -n (scripts/44-hyprland-power.sh installs both).
Singleton {
    id: root
    readonly property string helper: "/usr/local/sbin/hnp-power"
    readonly property string bat: "/sys/class/power_supply/BAT0"

    property bool helperOk: false
    property bool acOnline: false
    property string current: ""                 // platform_profile now
    property string profileAc: ""               // from /etc/tlp.d/60-hnp-power.conf
    property string profileBat: ""
    property int endThreshold: 100
    readonly property bool protection: endThreshold < 100
    property int limit: 80                      // stop charging at: the udev rule, else UPower's default
    property int startLimit: 75                 // charge again below

    function trim(f: var): string { return (f.text() || "").trim(); }
    function refresh(): void {
        for (const f of [ac, prof, end]) f.reload();
        root.acOnline = trim(ac) === "1";
        root.current = trim(prof);
        root.endThreshold = parseInt(trim(end)) || 100;
        etc.running = true;
    }
    function parseEtc(c: string): void {
        const m1 = c.match(/^PLATFORM_PROFILE_ON_AC=(\S+)/m), m2 = c.match(/^PLATFORM_PROFILE_ON_BAT=(\S+)/m);
        root.profileAc = m1 ? m1[1] : "";
        root.profileBat = m2 ? m2[1] : "";
        const r = c.match(/CHARGE_LIMIT}="(\d+),(\d+)"/);
        root.startLimit = r ? parseInt(r[1]) : 75;
        root.limit = r ? parseInt(r[2]) : 80;
    }
    // what each source uses: the configured one, else (for the current source) what is set now
    function modeFor(onAc: bool): string {
        const set = onAc ? root.profileAc : root.profileBat;
        return set !== "" ? set : (onAc === root.acOnline ? root.current : "");
    }

    function run(args: list<string>): void { sudo.command = ["sudo", "-n", root.helper].concat(args); sudo.running = true; }
    function setProfile(onAc: bool, mode: string): void {
        if (onAc) root.profileAc = mode; else root.profileBat = mode;   // shown at once
        root.run(["profile", onAc ? "ac" : "bat", mode]);
    }
    function setLimit(end: int, start: int): void {
        root.limit = end; root.startLimit = start;
        root.run(["limit", String(end), String(start)]);
    }
    function setProtection(on: bool): void {
        root.endThreshold = on ? root.limit : 100;                      // shown at once
        upower.command = ["busctl", "call", "--system", "org.freedesktop.UPower",
                          "/org/freedesktop/UPower/devices/battery_BAT0", "org.freedesktop.UPower.Device",
                          "EnableChargeThreshold", "b", on ? "true" : "false"];
        upower.on = on;
        upower.running = true;
    }

    FileView { id: ac; path: "/sys/class/power_supply/AC/online"; blockLoading: true }
    FileView { id: prof; path: "/sys/firmware/acpi/platform_profile"; blockLoading: true }
    FileView { id: end; path: root.bat + "/charge_control_end_threshold"; blockLoading: true }
    // the helper's files may not exist yet: read them quietly
    Process {
        id: etc
        command: ["sh", "-c", "cat /etc/tlp.d/60-hnp-power.conf /etc/udev/rules.d/61-hnp-charge-limit.rules 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.parseEtc(text) }
    }

    Process {
        id: sudo
        onExited: root.refresh()
    }
    Process {
        id: upower
        property bool on: false
        // UPower writes its own limit; with the helper, put ours back
        onExited: { if (on && root.helperOk) root.run(["limit", String(root.limit), String(root.startLimit)]); else root.refresh(); }
    }
    Process {
        running: true
        command: ["sudo", "-n", "-l", root.helper]
        onExited: (code) => root.helperOk = code === 0
    }
    property bool watching: false               // the battery card is open
    Timer { running: root.watching; repeat: true; interval: 3000; triggeredOnStart: true; onTriggered: root.refresh() }
}
