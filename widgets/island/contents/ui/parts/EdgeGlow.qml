import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "../theme"

// EdgeGlow: the themes' colour at the perimeter (Pearl Frost: rose → ice blue, Dusk Prism: teal → violet).
// A thin rim in a two-colour gradient, plus a soft glow from it inside and outside the island.
// The gradient drifts slowly so the colours trade sides and back (about 9 s each way) and the glow
// gently breathes. Takes no clicks; the animation only runs while the glow is visible.
Item {
    id: g
    property real radius: 0
    property real rimWidth: 2        // the thin outline
    property real glowWidth: 7       // the band that is blurred into the glow
    property real glowBlur: 40       // how far the glow spreads (MultiEffect blurMax)
    property bool running: visible
    property real drift: 0       // 0 = A left, B right; 1 = swapped
    property real breath: 0      // 0..1, glow strength
    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1

    // Gradient source: twice the island's width, slid sideways by `drift`.
    Item {
        id: src
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: true
        Rectangle {
            width: src.width * 2; height: src.height
            x: -src.width * g.drift
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Look.edgeA }
                GradientStop { position: 0.5; color: Look.edgeB }
                GradientStop { position: 1.0; color: Look.edgeA }
            }
        }
    }
    // Where the rim is drawn: a rounded outline.
    Rectangle {
        id: ringMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(width * g.dpr, height * g.dpr)
        antialiasing: true
        radius: g.radius
        color: "transparent"
        border.width: g.rimWidth
        border.color: "white"
    }
    // Wider outline for the glow (blurred below).
    Rectangle {
        id: wideMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(width * g.dpr, height * g.dpr)
        antialiasing: true
        radius: g.radius
        color: "transparent"
        border.width: g.glowWidth
        border.color: "white"
    }
    MultiEffect {
        id: wide
        anchors.fill: parent
        visible: false
        layer.enabled: true
        source: src
        maskEnabled: true
        maskSource: wideMask
        maskThresholdMin: 0.5    // with spread 1: mask alpha passes through smoothly (soft, antialiased edge)
        maskSpreadAtMin: 1.0
    }
    // Glow: the wide outline, blurred, so it fades into the island and out into the shadow.
    MultiEffect {
        anchors.fill: parent
        source: wide
        blurEnabled: true
        blur: 1.0
        blurMax: g.glowBlur
        opacity: (Look.light ? 0.55 : 0.7) + 0.25 * g.breath
    }
    // Rim.
    MultiEffect {
        anchors.fill: parent
        source: src
        maskEnabled: true
        maskSource: ringMask
        maskThresholdMin: 0.5    // with spread 1: mask alpha passes through smoothly (soft, antialiased edge)
        maskSpreadAtMin: 1.0
        opacity: (Look.light ? 0.75 : 0.85) + 0.15 * g.breath
    }

    SequentialAnimation on drift {
        running: g.running
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 1; duration: 9000; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1; to: 0; duration: 9000; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on breath {
        running: g.running
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 1; duration: 3000; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1; to: 0; duration: 3000; easing.type: Easing.InOutSine }
    }
}
