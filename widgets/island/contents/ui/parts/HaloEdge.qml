import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "../theme"

// HaloEdge: Halo Glass's brighter, refracted lower edge. The island's outline, faint along the top and
// sides and brightening towards the bottom, where an ice → iris → champagne band of light sits on the
// edge with a soft glow rising into the glass. The light drifts slowly along the edge.
Item {
    id: h
    property real radius: 0
    property bool running: visible
    property real drift: 0
    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1

    // Colour: iridescent band along the bottom (slid by drift), fading out upwards.
    Item {
        id: src
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: true
        Rectangle {
            width: src.width * 2; height: src.height
            x: -src.width * h.drift
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.00; color: "#9fd2ff" }
                GradientStop { position: 0.20; color: "#b9a8ff" }
                GradientStop { position: 0.35; color: "#ffe2b8" }
                GradientStop { position: 0.50; color: "#9fd2ff" }
                GradientStop { position: 0.70; color: "#b9a8ff" }
                GradientStop { position: 0.85; color: "#ffe2b8" }
                GradientStop { position: 1.00; color: "#9fd2ff" }
            }
        }
    }
    // Strength: faint at the top, bright at the bottom.
    Rectangle {
        id: fade
        anchors.fill: parent
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.16) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0) }
        }
    }
    MultiEffect {
        id: tinted
        anchors.fill: parent
        visible: false
        layer.enabled: true
        source: src
        maskEnabled: true
        maskSource: fade
        maskThresholdMin: 0.0
        maskSpreadAtMin: 1.0
    }
    // The outline.
    Rectangle {
        id: ring
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(width * h.dpr, height * h.dpr)
        antialiasing: true
        radius: h.radius
        color: "transparent"
        border.width: 1.5
        border.color: "white"
    }
    // The light pooling at the bottom: a thick lower band, blurred into a glow.
    Rectangle {
        id: pool
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(width * h.dpr, height * h.dpr)
        antialiasing: true
        radius: h.radius
        color: "transparent"
        border.width: 6
        border.color: "white"
    }
    MultiEffect {
        id: poolTinted
        anchors.fill: parent
        visible: false
        layer.enabled: true
        source: tinted
        maskEnabled: true
        maskSource: pool
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    MultiEffect {
        anchors.fill: parent
        source: poolTinted
        blurEnabled: true
        blur: 1.0
        blurMax: 24
        opacity: 0.55
    }
    MultiEffect {
        anchors.fill: parent
        source: tinted
        maskEnabled: true
        maskSource: ring
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
        opacity: 0.9
    }

    NumberAnimation on drift {
        running: h.running
        loops: Animation.Infinite
        from: 0; to: 1
        duration: 16000
    }
}
