import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../../adapters"
import "../../parts"
import "../../theme"

// Equalizer: 10 bands (31 Hz – 16 kHz, ±12 dB) for everything you hear. It's a PipeWire filter that
// WirePlumber puts in front of your output device (island-helper.py eq). Off = flat, your curve is kept.
ColumnLayout {
    id: sec
    spacing: 6
    property bool supported: false
    property bool installed: false
    property bool busy: false
    property var freqs: [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    property var gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    readonly property bool on: Plasmoid.configuration.eqOn

    readonly property var presets: [
        { name: "Flat", g: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { name: "Bass", g: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
        { name: "Vocal", g: [-2, -2, -1, 1, 3, 4, 3, 1, 0, -1] },
        { name: "Treble", g: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
        { name: "Loudness", g: [5, 4, 2, 0, -1, 0, 1, 2, 4, 5] }
    ]

    Helper { id: helper }

    function savedGains() {
        var a = String(Plasmoid.configuration.eqGains || "").split(",").map(Number)
        return a.length === 10 && a.every(function (x) { return isFinite(x) }) ? a : null
    }
    function same(a, b) { for (var i = 0; i < 10; i++) if (Math.abs(a[i] - b[i]) > 0.01) return false; return true }
    // Send the curve (or flat, when off) to PipeWire; at most one call in flight, the latest wins.
    property bool sending: false
    property bool again: false
    function push() {
        if (!installed) return
        if (sending) { again = true; return }
        sending = true
        var g = on ? gains : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        helper.run(["eq", "set", g.map(function (x) { return x.toFixed(1) }).join(",")], function () {
            sending = false
            if (again) { again = false; push() }
        })
    }
    Timer { id: pushSoon; interval: 90; onTriggered: sec.push() }
    function setGain(i, v) {
        var g = gains.slice(); g[i] = Math.round(Math.max(-12, Math.min(12, v)) * 2) / 2
        if (g[i] === gains[i]) return
        gains = g
        if (on) pushSoon.restart()
    }
    function save() { Plasmoid.configuration.eqGains = gains.join(",") }
    function usePreset(p) { gains = p.g.slice(); save(); if (!on) Plasmoid.configuration.eqOn = true; else push() }
    onOnChanged: push()

    Component.onCompleted: helper.run(["eq", "status"], function (r) {
        if (!r || r.error) return
        supported = true
        installed = r.installed
        if (r.freqs && r.freqs.length === 10) freqs = r.freqs
        gains = savedGains() || (r.installed && on ? r.gains : gains)
    })

    // ---- not set up yet ----
    RowLayout {
        visible: !sec.installed
        Layout.fillWidth: true
        spacing: 8
        Text {
            Layout.fillWidth: true
            text: "Shape the sound of everything you hear (adds a PipeWire filter in front of your output)"
            wrapMode: Text.Wrap
            color: Look.text2
            font.pixelSize: Look.fs(11)
        }
        PillButton {
            text: sec.busy ? "Setting up…" : "Turn on"
            primary: true
            onClicked: {
                if (sec.busy) return
                sec.busy = true
                helper.run(["eq", "setup"], function (r) {
                    sec.busy = false
                    if (!r || r.error) return
                    sec.installed = r.installed
                    Plasmoid.configuration.eqOn = true
                    sec.push()
                })
            }
        }
    }

    // ---- presets, on/off, remove ----
    Flow {
        visible: sec.installed
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: sec.presets
            delegate: Rectangle {
                required property var modelData
                readonly property bool current: sec.on && sec.same(sec.gains, modelData.g)
                height: 24; radius: 12
                width: presetText.implicitWidth + 20
                color: current ? Look.dark : presetArea.containsMouse ? Look.surface3 : Look.surface2
                Text {
                    id: presetText
                    anchors.centerIn: parent
                    text: modelData.name
                    color: current ? Look.inverse : Look.text
                    font.pixelSize: Look.fs(10); font.weight: Font.Medium
                }
                MouseArea {
                    id: presetArea
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sec.usePreset(modelData)
                }
            }
        }
        Rectangle {   // on / off
            height: 24; radius: 12
            width: onText.implicitWidth + 20
            color: sec.on ? Look.surface2 : Look.dark
            Text {
                id: onText
                anchors.centerIn: parent
                text: sec.on ? "On" : "Off"
                color: sec.on ? Look.text : Look.inverse
                font.pixelSize: Look.fs(10); font.weight: Font.DemiBold
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Plasmoid.configuration.eqOn = !sec.on
            }
        }
        IconButton {
            size: 24; iconSize: 12
            icon: "edit-delete-symbolic"
            tip: "Remove the equalizer (takes the filter out of PipeWire)"
            onClicked: helper.run(["eq", "remove"], function (r) { if (r && !r.error) sec.installed = r.installed })
        }
    }

    // ---- the bands ----
    Row {
        id: bands
        visible: sec.installed
        Layout.fillWidth: true
        Layout.preferredHeight: 118
        opacity: sec.on ? 1 : 0.45
        readonly property real cell: width / 10
        Repeater {
            model: 10
            delegate: Item {
                id: band
                required property int index
                width: bands.cell; height: bands.height
                readonly property real g: sec.gains[index]
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: (band.g > 0 ? "+" : "") + (band.g % 1 ? band.g.toFixed(1) : band.g)
                    color: band.g !== 0 ? Look.text : Look.text3
                    font.pixelSize: Look.fs(9); font.features: Look.tnum
                }
                Item {
                    id: track
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top; anchors.topMargin: 16
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                    width: 22
                    Rectangle {   // rail
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4; height: parent.height; radius: 2
                        color: Look.track
                    }
                    Rectangle {   // 0 dB tick
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height / 2 - 0.5
                        width: 10; height: 1
                        color: Look.text3
                    }
                    Rectangle {   // fill from 0 dB to the value
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4; radius: 2
                        readonly property real mid: track.height / 2
                        readonly property real pos: mid - band.g / 12 * mid
                        y: Math.min(mid, pos); height: Math.abs(pos - mid)
                        color: Look.dark
                    }
                    Rectangle {   // knob
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 12; height: 12; radius: 6
                        y: track.height / 2 - band.g / 12 * track.height / 2 - 6
                        color: Look.dark
                        border.width: 2; border.color: Look.island
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        preventStealing: true
                        cursorShape: Qt.SizeVerCursor
                        enabled: sec.on
                        function setFrom(y) { var h = track.height; sec.setGain(band.index, (h / 2 - (y - 6)) / (h / 2) * 12) }
                        onPressed: function (m) { setFrom(m.y) }
                        onPositionChanged: function (m) { if (pressed) setFrom(m.y) }
                        onReleased: sec.save()
                        onDoubleClicked: { sec.setGain(band.index, 0); sec.save() }
                        onWheel: function (w) { sec.setGain(band.index, band.g + (w.angleDelta.y > 0 ? 0.5 : -0.5)); sec.save() }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: sec.freqs[band.index] >= 1000 ? (sec.freqs[band.index] / 1000) + "k" : sec.freqs[band.index]
                    color: Look.text2
                    font.pixelSize: Look.fs(9); font.features: Look.tnum
                }
            }
        }
    }
}
