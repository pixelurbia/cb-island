import QtQuick
import QtQuick.Effects
import "../theme"

// SpectrumRibbons: Prism Glass's "folded spectra": two soft ribbons of fine lines that twist through
// the island. Drawn once (twice the island's width, one wave per width, so it loops seamlessly) and
// slid sideways on the GPU, so the motion costs next to nothing. Colours follow the open tab's accent.
Item {
    id: r
    property color accent: Look.pageAccent
    property bool running: visible
    property real phase: 0          // 0..1: how far the waves have slid (one full loop)
    clip: true

    Canvas {
        id: canvas
        width: Math.max(2, r.width * 2)
        height: r.height
        x: -r.width * r.phase
        visible: false
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var W = r.width, H = height
            if (W < 10 || H < 10) return
            function css(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
            var violet = Qt.rgba(0.55, 0.42, 0.96, 1), blue = Qt.rgba(0.42, 0.55, 0.98, 1)
            // A ribbon: n lines around a sine centre line; their spread swells and pinches (the fold).
            function ribbon(cy, amp, phase, spread, n, cA, cB, alpha) {
                var g = ctx.createLinearGradient(0, 0, 2 * W, 0)
                g.addColorStop(0.0, css(cA, alpha)); g.addColorStop(0.25, css(cB, alpha))
                g.addColorStop(0.5, css(cA, alpha)); g.addColorStop(0.75, css(cB, alpha)); g.addColorStop(1.0, css(cA, alpha))
                ctx.strokeStyle = g
                ctx.lineWidth = 1
                for (var k = 0; k < n; k++) {
                    var off = (k - (n - 1) / 2) / ((n - 1) / 2)     // -1..1
                    ctx.beginPath()
                    for (var x = 0; x <= 2 * W; x += 6) {
                        var t = 2 * Math.PI * x / W + phase
                        var y = cy + amp * Math.sin(t) + off * spread * Math.cos(t * 1.0 + 0.9)
                        if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                }
            }
            ribbon(H * 0.58, H * 0.30, 0.0, H * 0.16, 18, r.accent, violet, 0.30)
            ribbon(H * 0.42, H * 0.22, 2.2, H * 0.10, 12, blue, r.accent, 0.20)
        }
    }
    Connections { target: r; function onAccentChanged() { canvas.requestPaint() } }

    // Softened a little, like light through smoked glass.
    MultiEffect {
        width: canvas.width; height: canvas.height
        x: canvas.x
        source: canvas
        blurEnabled: true
        blur: 0.35
        blurMax: 12
        autoPaddingEnabled: false
    }

    NumberAnimation on phase {
        running: r.running
        loops: Animation.Infinite
        from: 0; to: 1
        duration: 26000
    }
}
