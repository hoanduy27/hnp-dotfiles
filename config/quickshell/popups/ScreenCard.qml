import QtQuick
import qs
import qs.services

// Screen card (settings → Screen): what happens after inactivity, separately plugged in
// and on battery: dim, lock, screens off, suspend. A playing video or a call still pauses
// it (apps that block idle). services/IdleSettings.qml saves it, hypr/scripts/idle.sh applies.
Column {
    id: root
    property bool shown: false
    width: 296
    spacing: 6
    property string src: "ac"
    onShownChanged: if (shown) src = PowerSettings.acOnline ? "ac" : "bat"

    function opts(list: var): var { return list.map(m => ({ value: m, label: m === 0 ? "Off" : m + "m" })); }
    component Label: Text {
        leftPadding: 4
        color: Qt.rgba(1, 1, 1, 0.7); font.family: Theme.fontList; font.pointSize: 9
    }

    CardHeader { icon: "󰍹"; title: "Screen"; note: "after inactivity"; showSwitch: false }
    Segmented {
        model: [{ value: "ac", label: "󰚥  Plugged in" }, { value: "bat", label: "󰁹  On battery" }]
        selected: root.src
        onPicked: (v) => root.src = v
    }
    Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

    Label { text: "Dim the screen" }
    Segmented {
        model: root.opts([0, 1, 2, 4, 10])
        selected: IdleSettings.get(root.src, "dim")
        onPicked: (v) => IdleSettings.set(root.src, "dim", v)
    }
    Label { text: "Lock" }
    Segmented {
        model: root.opts([0, 2, 3, 5, 10, 15])
        selected: IdleSettings.get(root.src, "lock")
        onPicked: (v) => IdleSettings.set(root.src, "lock", v)
    }
    Label { text: "Turn the screens off" }
    Segmented {
        model: root.opts([0, 3, 4, 6, 10, 20])
        selected: IdleSettings.get(root.src, "off")
        onPicked: (v) => IdleSettings.set(root.src, "off", v)
    }
    Label { text: "Suspend" }
    Segmented {
        model: root.opts([0, 10, 15, 30, 60])
        selected: IdleSettings.get(root.src, "suspend")
        onPicked: (v) => IdleSettings.set(root.src, "suspend", v)
    }
}
