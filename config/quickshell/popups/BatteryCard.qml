import QtQuick
import Quickshell
import qs
import qs.services

// Battery card (bar battery module), GNOME Settings' Power panel in small:
//   Battery mode, separately on battery and plugged in: Efficient / Balanced / Optimized
//   (platform profile low-power / balanced / performance, through TLP)
//   Battery charging: Maximize Charge or Preserve Battery Health (UPower, as GNOME),
//   and with the latter, where charging stops
// services/PowerSettings.qml does the work.
Column {
    id: root
    property bool shown: false
    width: 296
    spacing: 6
    onShownChanged: { PowerSettings.watching = shown; customPicked = false; resetDrag(); }
    function resetDrag(): void { dragEnd = PowerSettings.limit; dragStart = PowerSettings.startLimit; }

    readonly property var modes: [
        { value: "low-power", label: "Efficient" },
        { value: "balanced", label: "Balanced" },
        { value: "performance", label: "Optimized" }
    ]
    readonly property var presets: [60, 70, 80, 90]
    readonly property var limits: presets.map(v => ({ value: v, label: v + "%" })).concat([{ value: "custom", label: "Custom" }])
    // a preset is "stop at N, charge again below N - 5"; anything else is custom
    property bool customPicked: false
    readonly property bool isPreset: presets.includes(PowerSettings.limit) && PowerSettings.startLimit === PowerSettings.limit - 5
    readonly property bool custom: customPicked || !isPreset
    // the sliders' values while dragging; sent to the helper when the drag ends
    property int dragEnd: PowerSettings.limit
    property int dragStart: PowerSettings.startLimit
    component Label: Text {
        leftPadding: 4
        color: Qt.rgba(1, 1, 1, 0.7); font.family: Theme.fontList; font.pointSize: 9
    }
    component Section: Text {
        leftPadding: 4; topPadding: 2
        color: Theme.white; font.family: Theme.fontList; font.pointSize: 10; font.bold: true
    }
    component Choice: Rectangle {
        id: ch
        property string title: ""
        property string subtitle: ""
        property bool on: false
        signal clicked
        property bool info: false          // the (i) button shows the subtitle
        width: root.width; height: info ? 30 + desc.implicitHeight + 6 : 30; radius: 8
        color: m.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : on ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
        Rectangle {        // radio
            id: dot
            anchors { left: parent.left; leftMargin: 8; top: parent.top; topMargin: 7 }
            width: 16; height: 16; radius: 8
            color: "transparent"; border.width: 2; border.color: ch.on ? Theme.accent : Qt.rgba(1, 1, 1, 0.4)
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.accent; visible: ch.on }
        }
        Text {
            anchors { left: dot.right; leftMargin: 10; verticalCenter: dot.verticalCenter }
            text: ch.title; color: Theme.white; font.family: Theme.fontList; font.pointSize: 10; font.bold: ch.on
        }
        Text {
            id: desc
            visible: ch.info
            anchors { left: dot.right; leftMargin: 10; right: parent.right; rightMargin: 8; top: dot.bottom; topMargin: 5 }
            wrapMode: Text.WordWrap
            text: ch.subtitle; color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 8
        }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.clicked() }
        Text {             // (i): above the row's MouseArea
            anchors { right: parent.right; rightMargin: 10; verticalCenter: dot.verticalCenter }
            text: "󰋽"
            color: ch.info || im.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.5)
            font.family: Theme.iconFont; font.pointSize: 11
            MouseArea { id: im; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.info = !ch.info }
        }
    }

    CardHeader {
        icon: PowerSettings.acOnline ? "󰂄" : "󰁹"
        title: "Battery"
        note: Sys.batCap + "% · " + (Sys.batStatus === "Not charging" && PowerSettings.protection ? "held at the limit" : Sys.batStatus.toLowerCase())
        showSwitch: false
    }

    Section { text: "Battery mode" }
    Label { text: "On battery" }
    Segmented {
        model: root.modes
        enabled: PowerSettings.helperOk
        selected: PowerSettings.modeFor(false)
        onPicked: (v) => PowerSettings.setProfile(false, v)
    }
    Label { text: "Plugged in" }
    Segmented {
        model: root.modes
        enabled: PowerSettings.helperOk
        selected: PowerSettings.modeFor(true)
        onPicked: (v) => PowerSettings.setProfile(true, v)
    }

    Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
    Section { text: "Battery charging" }
    Choice {
        title: "Maximize Charge"
        subtitle: "Uses all battery capacity. Degrades batteries more quickly."
        on: !PowerSettings.protection
        onClicked: PowerSettings.setProtection(false)
    }
    Choice {
        title: "Preserve Battery Health"
        subtitle: "Increases battery longevity by maintaining lower charge levels"
        on: PowerSettings.protection
        onClicked: PowerSettings.setProtection(true)
    }
    Label {
        visible: PowerSettings.protection
        text: "Stop charging at" + (root.custom ? "" : "  (charges again below " + (PowerSettings.limit - 5) + "%)")
    }
    Segmented {
        visible: PowerSettings.protection
        model: root.limits
        enabled: PowerSettings.helperOk
        selected: root.custom ? "custom" : PowerSettings.limit
        onPicked: (v) => {
            if (v === "custom") { root.customPicked = true; root.resetDrag(); return; }
            root.customPicked = false;
            PowerSettings.setLimit(v, v - 5);
        }
    }
    // custom: stop at 50-100 %, charge again below 0 .. stop - 1 %
    CardSlider {
        visible: PowerSettings.protection && root.custom
        enabled: PowerSettings.helperOk
        icon: "󰂅"
        value: (root.dragEnd - 50) / 50
        valueText: "stop " + root.dragEnd + "%"
        onMoved: (v) => {
            root.dragEnd = Math.round(50 + v * 50);
            if (root.dragStart >= root.dragEnd) root.dragStart = root.dragEnd - 1;
        }
        onReleased: PowerSettings.setLimit(root.dragEnd, root.dragStart)
    }
    CardSlider {
        visible: PowerSettings.protection && root.custom
        enabled: PowerSettings.helperOk
        icon: "󰂃"
        value: root.dragStart / Math.max(1, root.dragEnd - 1)
        valueText: "below " + root.dragStart + "%"
        onMoved: (v) => root.dragStart = Math.round(v * (root.dragEnd - 1))
        onReleased: PowerSettings.setLimit(root.dragEnd, root.dragStart)
    }
    Text {
        visible: !PowerSettings.helperOk
        width: parent.width
        leftPadding: 4
        wrapMode: Text.WordWrap
        text: "Power mode and the charge limit need root: run scripts/44-hyprland-power.sh once."
        color: Qt.rgba(1, 1, 1, 0.6); font.family: Theme.fontList; font.pointSize: 8
    }
}
