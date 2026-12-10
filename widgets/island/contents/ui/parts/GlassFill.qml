import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window

// GlassFill: the desktop wallpaper, blurred and lined up with where this item sits on screen,
// cut to a rounded rectangle. Put it under a translucent veil for frosted glass.
// (Plasma gives widgets no live blur, so this is the wallpaper, not the windows behind.)
Item {
    id: glass

    property string wallpaper: ""     // absolute path
    property real radius: 0
    property real bleed: 48           // the blur reads this far past the edges, so they stay clean
    property real blurMax: 64
    property real saturation: 0.55    // vibrancy: glass looks richer than what's behind it
    property real brightness: 0.10

    // Wallpaper top-left, in this item's coordinates minus the bleed.
    readonly property point origin: {
        glass.x; glass.y; glass.width; glass.height; glass.visible   // re-evaluate as we move
        var w = glass.Window.window
        var p = glass.mapToItem(null, -bleed, -bleed)
        return Qt.point((w ? w.x - (w.screen ? w.screen.virtualX : 0) : 0) + p.x,
                        (w ? w.y - (w.screen ? w.screen.virtualY : 0) : 0) + p.y)
    }

    Item {
        id: source
        x: -glass.bleed; y: -glass.bleed
        width: glass.width + 2 * glass.bleed
        height: glass.height + 2 * glass.bleed
        visible: false
        layer.enabled: glass.visible && glass.wallpaper.length > 0
        clip: true
        Image {
            x: -glass.origin.x
            y: -glass.origin.y
            width: glass.Screen.width
            height: glass.Screen.height
            source: glass.wallpaper.length ? "file://" + glass.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: Math.round(glass.Screen.width / 3)   // blurred anyway; keep it cheap
            asynchronous: true
            cache: true
        }
    }
    MultiEffect {
        id: blurred
        anchors.fill: source
        visible: false
        layer.enabled: source.layer.enabled
        source: source
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1.0
        blurMax: glass.blurMax
        blurMultiplier: 0.5
        saturation: glass.saturation
        brightness: glass.brightness
    }
    // MultiEffect's own mask blanks the output here, so a Shape filled with the texture
    // gives the rounded corners instead.
    Shape {
        anchors.fill: source
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillItem: blurred
            PathRectangle {
                x: glass.bleed; y: glass.bleed
                width: glass.width; height: glass.height
                radius: Math.min(glass.radius, glass.height / 2, glass.width / 2)
            }
        }
    }
}
