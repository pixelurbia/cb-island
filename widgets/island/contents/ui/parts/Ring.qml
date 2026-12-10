import QtQuick
import "../theme"

// Ring: a progress ring with a faint full track (Isle's timer/alert ring). value = fraction shown.
Canvas {
    id: ring
    property real value: 0
    property color color: Look.text
    property color trackColor: Look.track
    property real lineWidth: 6
    implicitWidth: 104; implicitHeight: 104
    antialiasing: true

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var r = Math.min(width, height) / 2 - lineWidth / 2 - 1
        var cx = width / 2, cy = height / 2
        ctx.lineCap = "round"
        ctx.lineWidth = lineWidth
        ctx.strokeStyle = trackColor
        ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke()
        var v = Math.max(0, Math.min(1, value))
        if (v > 0.001) {
            ctx.strokeStyle = color
            ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + v * Math.PI * 2); ctx.stroke()
        }
    }
    onValueChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
}
