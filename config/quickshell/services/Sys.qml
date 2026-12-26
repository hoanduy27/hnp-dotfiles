pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// System stats for the center bar (cpu, memory, filesystem, wifi, battery)
// from scripts/sysinfo.sh, plus the backlight read straight from sysfs.
Singleton {
    id: root
    property int cpuSum: 0
    property int cpuLoad: 0
    property int memMB: 0
    property int fsPct: 0
    property int batCap: 0
    property string batStatus: "Unknown"
    property bool wifiUp: false
    property string ssid: ""
    property int signal: 0
    property string up: "0 KB/s"
    property string down: "0 KB/s"
    property int brightnessPct: 0

    Process {
        running: true
        command: Theme.daemon([Theme.scripts + "/sysinfo.sh"])
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const j = JSON.parse(line);
                    for (const k in j) root[k] = j[k];
                } catch (e) {}
            }
        }
    }

    // backlight: intel_backlight, refreshed fast so brightness keys feel live
    FileView { id: cur; path: "/sys/class/backlight/intel_backlight/actual_brightness"; blockLoading: true }
    FileView { id: max; path: "/sys/class/backlight/intel_backlight/max_brightness"; blockLoading: true }
    Timer {
        interval: 250; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            cur.reload();
            const m = parseInt(max.text()), c = parseInt(cur.text());
            if (m > 0) root.brightnessPct = Math.round(100 * c / m);
        }
    }
}
