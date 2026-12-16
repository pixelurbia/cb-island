import QtQuick
import QtQuick.Effects
import "../theme"

// SeekBar: the music progress bar, in one of several styles (Settings → Appearance → Music progress):
//   0 Line     a thin rounded bar
//   1 Wave     the played part is a gently moving wave while music plays
//   2 Bars     a waveform-like row of bars, the played ones lit
//   3 Dots     a row of dots; the current one is larger
//   4 Capsule  a thick, glowing capsule
// Click or drag to seek when interactive.
Item {
    id: bar
    property int style: 0
    property real value: 0              // 0..1
    property bool playing: false
    property bool interactive: false
    property color fill: Look.text
    property color trackColor: Look.track
    property string seed: ""            // the track title: the Bars pattern is fixed per track
    signal moved(real value)

    readonly property real v: Math.max(0, Math.min(1, value))
    implicitHeight: style === 2 ? 22 : style === 4 ? 16 : style === 1 ? 16 : 14
    implicitWidth: 200

    // ---- 0 Line ----
    LevelBar {
        visible: bar.style === 0 || bar.style > 4
        anchors.fill: parent
        thickness: 5
        value: bar.v
        fill: bar.fill
        trackColor: bar.trackColor
    }

    // ---- 1 Wave ----
    Item {
        visible: bar.style === 1
        anchors.fill: parent
        Rectangle {   // the rest of the track: flat
            x: wave.width; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - wave.width); height: 3; radius: 1.5
            color: bar.trackColor
        }
        Canvas {
            id: wave
            property real phase: 0
            width: Math.max(1, parent.width * bar.v)
            height: parent.height
            onPhaseChanged: requestPaint()
            onWidthChanged: requestPaint()
            Connections { target: bar; function onFillChanged() { wave.requestPaint() } function onPlayingChanged() { wave.requestPaint() } }
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var c = bar.fill
                ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 1)
                ctx.lineWidth = 3
                ctx.lineCap = "round"
                var amp = bar.playing ? height * 0.26 : 0.0
                ctx.beginPath()
                for (var x = 1.5; x <= width - 1.5; x += 1) {
                    // the wave settles to flat right before the knob, so it meets the knob cleanly
                    var fade = Math.min(1, (width - x) / 14)
                    var y = height / 2 + amp * fade * Math.sin(x / 5.2 - phase)
                    if (x === 1.5) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                }
                ctx.stroke()
            }
            NumberAnimation on phase {
                running: bar.style === 1 && bar.playing && bar.visible
                loops: Animation.Infinite
                from: 0; to: 2 * Math.PI
                duration: 1400
            }
        }
        Rectangle {   // knob
            width: 4; height: parent.height * 0.9; radius: 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, wave.width - 2)
            color: bar.fill
        }
    }

    // ---- 2 Bars ----
    Row {
        id: bars
        visible: bar.style === 2
        anchors.fill: parent
        spacing: 2
        readonly property int n: Math.max(8, Math.floor((width + spacing) / 5))
        readonly property var heights: {
            // a fixed, waveform-ish pattern from the track title
            var h = [], s = 0, t = bar.seed || "cb"
            for (var i = 0; i < t.length; i++) s = (s * 31 + t.charCodeAt(i)) % 2147483647
            for (var k = 0; k < n; k++) {
                s = (s * 48271) % 2147483647
                var r = s / 2147483647
                var env = 0.55 + 0.45 * Math.sin(k / n * Math.PI)
                h.push(Math.max(0.18, Math.min(1, (0.25 + 0.75 * r) * env)))
            }
            return h
        }
        Repeater {
            model: bars.n
            Rectangle {
                required property int index
                readonly property bool lit: (index + 0.5) / bars.n <= bar.v
                width: 3; radius: 1.5
                height: Math.max(3, bars.height * bars.heights[index])
                anchors.verticalCenter: parent.verticalCenter
                color: lit ? bar.fill : bar.trackColor
                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }
    }

    // ---- 3 Dots ----
    Row {
        id: dots
        visible: bar.style === 3
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 0
        readonly property int n: Math.max(6, Math.floor(width / 9))
        readonly property int cur: Math.min(n - 1, Math.floor(bar.v * n))
        Repeater {
            model: dots.n
            Item {
                required property int index
                width: dots.width / dots.n; height: 10
                Rectangle {
                    anchors.centerIn: parent
                    readonly property bool here: index === dots.cur
                    width: here ? 8 : 4; height: width; radius: width / 2
                    color: index <= dots.cur ? bar.fill : bar.trackColor
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                }
            }
        }
    }

    // ---- 4 Capsule ----
    Item {
        visible: bar.style === 4
        anchors.fill: parent
        Rectangle {
            id: capTrack
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 10; radius: 5
            color: bar.trackColor
        }
        Rectangle {
            id: capFill
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, parent.width * bar.v); height: 10; radius: 5
            visible: bar.v > 0.001
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(bar.fill.r, bar.fill.g, bar.fill.b, 0.55) }
                GradientStop { position: 1.0; color: bar.fill }
            }
            Behavior on width { enabled: !area.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: bar.fill
                shadowBlur: 0.6
                shadowOpacity: bar.playing ? 0.55 : 0.25
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
            }
        }
    }

    // Seeking.
    MouseArea {
        id: area
        enabled: bar.interactive
        anchors.fill: parent
        anchors.topMargin: -4; anchors.bottomMargin: -4
        hoverEnabled: true
        cursorShape: bar.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        function emitAt(x) { bar.moved(Math.max(0, Math.min(1, x / width))) }
        onPressed: function(m) { emitAt(m.x) }
        onPositionChanged: function(m) { if (pressed) emitAt(m.x) }
    }
}
