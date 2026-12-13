pragma Singleton
import QtQuick

// Look: the island's light look, adapted from Isle's dark palette.
// Every colour, size and timing used by the island comes from here.

QtObject {
    // ---- user colours (Settings → Appearance → Colours; set from main.qml) ----
    // Three base colours; every surface, line and secondary text below is worked out from them.
    property color island: "#ffffff"        // background of the pill and island
    property color text: "#1c1c1e"          // main text and icons
    property color dark: "#1c1c1e"          // accent: primary buttons (play, start), single-colour tabs
    readonly property bool light: lum(island) > 0.5
    function lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // Glass veil strength: a dark background needs a stronger veil to read as dark over the wallpaper.
    function veil(a) { return light ? a : Math.min(0.9, a * 2.6) }

    // ---- surfaces ----
    // Glass look on: cards, chips and fields become translucent frosted panes instead of solid tints.
    // Set from main.qml.
    property bool glass: false
    readonly property color surface1: glass ? alpha(island, 0.42) : Qt.tint(island, alpha(text, 0.05))   // cards, rows, fields
    readonly property color surface2: glass ? alpha(island, 0.62) : Qt.tint(island, alpha(text, 0.10))   // tiles, pressed rows, open tab
    readonly property color surface3: glass ? alpha(island, 0.75) : Qt.tint(island, alpha(text, 0.18))   // dividers you can see
    readonly property color paneEdge: glass ? Qt.rgba(1, 1, 1, light ? 0.70 : 0.14) : "transparent"     // bright rim on glass panes
    readonly property real sheen: light ? 1 : 0.25                     // strength of white highlights on glass
    readonly property color hairline: alpha(text, 0.08)
    readonly property color hover: alpha(text, 0.05)
    readonly property color press: alpha(text, 0.09)
    readonly property color track: alpha(text, 0.10)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.22)

    // ---- text ----
    readonly property color text2: alpha(text, 0.56)   // secondary
    readonly property color text3: alpha(text, 0.34)   // tertiary, hints
    readonly property color inverse: lum(dark) > 0.6 ? "#1c1c1e" : "#ffffff"   // text on the accent fill

    // ---- accents (Apple light-mode values, as Isle uses the dark ones) ----
    readonly property color green: "#34c759"
    readonly property color red: "#ff3b30"
    readonly property color orange: "#ff9500"
    readonly property color blue: "#007aff"
    readonly property color indigo: "#5856d6"
    readonly property color pink: "#ff2d55"
    readonly property color purple: "#af52de"
    readonly property color teal: "#30b0c7"

    // ---- type ----
    readonly property string font: ""               // empty = the system sans font
    readonly property var tnum: ({ "tnum": 1 })    // tabular numbers for clocks and counters
    property real fontScale: 1.0                    // Settings → Appearance → Text size (island)
    property real pillFontScale: 1.0                // Settings → Appearance → Text size (pill)
    function fs(px) { return Math.max(7, Math.round(px * fontScale)) }
    function fsPill(px) { return Math.max(7, Math.round(px * pillFontScale)) }

    // ---- shape ----
    property real radiusIsland: 32                         // Settings → Appearance → Corners
    readonly property real radiusPeek: Math.min(26, radiusIsland)
    property real radiusPill: 30                           // capped at half the pill's height (= fully round)
    readonly property real radiusCard: 12
    readonly property real radiusTile: 8

    // ---- motion (ms); scaled by the caller with Kirigami.Units if wanted ----
    readonly property int fadeOut: 160
    readonly property int fadeIn: 320
    readonly property int fadeInDelay: 200
    readonly property int pageSlide: 260
    readonly property int quick: 120

    // Notification text arrives as a subset of HTML (<b>, <a>, <br>, &amp;…). Turn it into plain text.
    function plain(s) {
        if (!s) return ""
        return String(s)
            .replace(/<br\s*\/?>|<\/p>|<\/div>|<\/li>/gi, " ")
            .replace(/<[^>]*>/g, "")
            .replace(/&#(\d+);/g, function (m, n) { return String.fromCodePoint(parseInt(n, 10)) })
            .replace(/&#x([0-9a-f]+);/gi, function (m, n) { return String.fromCodePoint(parseInt(n, 16)) })
            .replace(/&nbsp;/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&apos;|&#39;/g, "'").replace(/&amp;/g, "&")
            .replace(/\s+/g, " ").trim()
    }
}
