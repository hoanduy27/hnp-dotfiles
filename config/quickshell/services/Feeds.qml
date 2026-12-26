pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// The polybar custom/script modules, reused unchanged: their stdout still
// carries polybar %{F..}/%{B..} tags, rendered by PolybarText.
Singleton {
    // polybar custom/script semantics (src/utils/command.cpp, src/adapters/script_runner.cpp):
    // stderr goes to the same pipe as stdout, and an interval script shows only its first line
    function polybarScript(name) { return ["sh", "-c", 'exec "$0" 2>&1', Theme.scripts + "/" + name]; }
    function firstLine(text) { const nl = text.indexOf("\n"); return nl < 0 ? text : text.slice(0, nl); }

    id: root
    property string cava: ""

    // tail = true modules
    Process {
        running: true
        command: root.polybarScript("cava.sh")
        stdout: SplitParser { onRead: (l) => root.cava = l }
    }

}
