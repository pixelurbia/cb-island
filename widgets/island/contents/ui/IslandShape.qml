import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "parts"
import "theme"

// IslandShape: the island that springs from a small pill into a peek or the full panel.
// The window never resizes mid-animation; only this body animates inside it.
//
// Looks (glassStyle): 0 solid white, 1 frosted glass, 2 clear glass.
// Glass = your desktop wallpaper, blurred and lined up with where the island sits on screen,
// under a white veil, with Isle's bright rim, a top sheen and an optional colour wash
// (from the album art). Plasma doesn't let widgets blur live windows, so over a window the
// glass shows the wallpaper, not the window.

Item {
    id: shape

    property string mode: "hidden"          // hidden | peek | expanded
    property int glassStyle: 1
    property string wallpaper: ""           // absolute path
    property color tint: "transparent"      // colour wash; transparent = none

    property real peekWidth: 380
    property real peekHeight: 52
    property real fullWidth: 620
    property real fullHeight: 236
    // Notch (Settings → Appearance → Pill style): the island hangs from the top edge with square top
    // corners. The body reaches `cut` px above the top, where the shape clips it off.
    property bool notch: false
    clip: notch
    readonly property real bodyHeight: body.height - body.cut
    property bool instant: false          // skip the spring (while dragging the height)
    property real pillWidth: 150
    property real pillHeight: 30
    readonly property real targetWidth: mode === "expanded" ? fullWidth : mode === "peek" ? peekWidth : pillWidth
    readonly property real targetHeight: mode === "expanded" ? fullHeight : mode === "peek" ? peekHeight : pillHeight
    readonly property real targetRadius: mode === "expanded" ? Look.radiusIsland : mode === "peek" ? Look.radiusPeek : Math.min(Look.radiusPill, pillHeight / 2)
    readonly property bool settled: Math.abs(body.width - targetWidth) < 1.5 && Math.abs(body.height - body.cut - targetHeight) < 1.5
    readonly property bool reduceMotion: Kirigami.Units.longDuration < 2
    readonly property bool glass: glassStyle > 0 && wallpaper.length > 0
    readonly property bool tinted: tint.a > 0.01

    default property alias content: inner.data

    // ---------- shadow (tinted by the wash colour when there is one) ----------
    MultiEffect {
        source: body
        anchors.fill: body
        shadowEnabled: true
        shadowColor: shape.tinted ? Qt.rgba(shape.tint.r * 0.6, shape.tint.g * 0.6, shape.tint.b * 0.6, 0.45) : Look.shadow
        shadowBlur: 1.0
        shadowVerticalOffset: 8
        shadowOpacity: body.opacity
        opacity: body.opacity
        Behavior on shadowColor { ColorAnimation { duration: 600 } }
    }

    // ---------- glass: blurred wallpaper behind the island ----------
    GlassFill {
        anchors.fill: body
        visible: shape.glass
        opacity: body.opacity
        wallpaper: shape.wallpaper
        radius: body.radius
        bleed: 64
    }

    // ---------- body: veil, wash, sheen, rim, content ----------
    Rectangle {
        id: body
        readonly property real cut: shape.notch ? Math.min(shape.targetRadius, shape.targetHeight / 2, shape.targetWidth / 2) : 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: -cut
        width: shape.targetWidth
        height: shape.targetHeight + cut
        radius: Math.min(shape.targetRadius, (height - cut) / 2, width / 2)
        opacity: shape.mode === "hidden" ? 0 : 1
        clip: true
        antialiasing: true
        // Veil: solid white, or a milky layer over the glass.
        color: !shape.glass ? Look.island
             : Look.liquid ? Look.alpha(Look.island, Look.liquidVeil)
             : shape.glassStyle === 1 ? Look.alpha(Look.island, Look.veil(0.30)) : Look.alpha(Look.island, Look.veil(0.16))
        border.width: 1
        border.color: Look.liquid ? Qt.rgba(1, 1, 1, 0.10) : shape.glass ? Look.alpha(Look.text, 0.10) : Look.hairline

        // Isle: stiffness 155 / damping 18 → about 3.5 % overshoot, settled in ~0.55 s.
        Behavior on width {
            enabled: !shape.reduceMotion
            SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.4; mass: 1.0 }
        }
        Behavior on height {
            enabled: !shape.reduceMotion && !shape.instant
            SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.4; mass: 1.0 }
        }
        Behavior on opacity { NumberAnimation { duration: Look.fadeOut } }
        Behavior on color { ColorAnimation { duration: 300 } }

        // Colour wash from the top-left (album colours while music plays).
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: shape.tinted
            opacity: 0.9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(shape.tint.r, shape.tint.g, shape.tint.b, 0.26) }
                GradientStop { position: 0.55; color: Qt.rgba(shape.tint.r, shape.tint.g, shape.tint.b, 0.08) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        // Prism Glass: slow spectral ribbons in the glass.
        SpectrumRibbons {
            anchors.fill: parent
            visible: Look.prism && shape.mode === "expanded"
            opacity: 0.85
            running: visible && !shape.reduceMotion
        }
        // Top sheen (glass catching light).
        Rectangle {
            visible: shape.glass
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: parent.height * 0.5
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35 * Look.sheen) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        // Bright inner rim, strongest at the top-left.
        Rectangle {
            visible: shape.glass
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.85 * Look.sheen)
            opacity: 0.9
        }

        Item {
            id: inner
            anchors.fill: parent
            anchors.topMargin: body.cut
            // Content: out fast, in after the island has nearly arrived.
            opacity: shape.mode !== "hidden" && shape.settled ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: inner.opacity < 0.5 ? Look.fadeIn : Look.fadeOut
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ---------- themes: colour at the edge (animated, subtle) ----------
    EdgeGlow {
        anchors.fill: body
        radius: body.radius
        visible: Look.mono && !Look.halo && body.opacity > 0.01
        opacity: body.opacity
        running: visible && !shape.reduceMotion
    }
    // Halo Glass: a brighter, refracted lower edge.
    HaloEdge {
        anchors.fill: body
        radius: body.radius
        visible: Look.halo && body.opacity > 0.01
        opacity: body.opacity
        running: visible && !shape.reduceMotion
    }
}
