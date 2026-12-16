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

    // ---- themes (Settings → Appearance → Theme; set from main.qml) ----
    // 0 = your own colours. 1 Pearl Frost (light) and 2 Dusk Prism (dark): fixed palettes, single-colour
    // tabs and accents, lifted cards, and an animated colour glow around the island's edge.
    // 4 Prism Glass and 5 Halo Glass (dark, liquid glass): smoked glass over the blurred wallpaper.
    //   Prism Glass: each tab has its own accent, slow spectral ribbons inside, a glow in the tab's colour.
    //   Halo Glass: a recessed content well, white open tab, and a brighter, refracted lower edge.
    property int theme: 0
    readonly property bool mono: theme > 0
    readonly property bool liquid: theme >= 4          // the glass themes
    readonly property bool prism: theme === 4
    readonly property bool halo: theme === 5
    // Prism Glass: the open tab's accent (set from IslandWindow); also the accent for buttons and bars.
    property color pageAccent: "#b79cff"
    readonly property var tabAccents: ({
        usage: "#9fd8ff", ask: "#b79cff", shelf: "#8ff0c8", clipboard: "#a9a6ff", controls: "#8fdcff",
        system: "#7fe3c9", calendar: "#d3a6ff", todo: "#ffc27a", notifications: "#9db4ff", lyrics: "#e59cf0",
        media: "#ff9ec4", search: "#7fe9f5", focus: "#ffab91", weather: "#9fd0ff"
    })
    function accentFor(id) { return tabAccents[id] || "#b79cff" }
    readonly property color edgeA: theme === 4 ? pageAccent : theme === 5 ? "#bfe0ff" : theme === 2 ? "#58dfda" : "#f7a8cb"
    readonly property color edgeB: theme === 4 ? "#8b6cf6" : theme === 5 ? "#b9a8ff" : theme === 2 ? "#a46cf8" : "#7fa1f4"
    // Theme palettes: background, text, accent.
    readonly property var palettes: ({ 1: ["#f3f5fd", "#22202e", "#29283d"], 2: ["#20293e", "#eef2fc", "#e1ecff"],
                                       4: ["#1c1a32", "#f1eefc", "#b79cff"], 5: ["#18213a", "#eef3fc", "#d4e6ff"] })
    // How opaque the smoked glass is (over the blurred wallpaper); without a wallpaper it's solid.
    readonly property real liquidVeil: theme === 4 ? 0.90 : 0.92

    // ---- surfaces ----
    // Glass look on: cards, chips and fields become translucent frosted panes instead of solid tints.
    // Set from main.qml.
    property bool glass: false
    readonly property bool panes: glass || liquid     // cards get a thin bright edge
    // Themes lift cards towards white (frosted panes) instead of shading them with the text colour.
    readonly property color surface1: liquid ? Qt.rgba(1, 1, 1, 0.055) : glass ? alpha(island, 0.42) : mono ? Qt.tint(island, Qt.rgba(1, 1, 1, light ? 0.72 : 0.06))
                                                                 : Qt.tint(island, alpha(text, 0.05))   // cards, rows, fields
    readonly property color surface2: liquid ? Qt.rgba(1, 1, 1, 0.10) : glass ? alpha(island, 0.62) : mono ? Qt.tint(island, Qt.rgba(1, 1, 1, light ? 0.95 : 0.11))
                                                                 : Qt.tint(island, alpha(text, 0.10))   // tiles, pressed rows, open tab
    readonly property color surface3: liquid ? Qt.rgba(1, 1, 1, 0.16) : glass ? alpha(island, 0.75) : Qt.tint(island, alpha(text, mono ? 0.12 : 0.18))   // dividers you can see
    readonly property color paneEdge: liquid ? Qt.rgba(1, 1, 1, 0.07) : glass ? Qt.rgba(1, 1, 1, light ? 0.70 : 0.14) : "transparent"     // bright rim on glass panes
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
    // In a theme the decorative accents turn into the theme's accent: colour stays at the edge (and in
    // album art). Red and green keep their meaning (alerts, badges, "on").
    readonly property color green: "#34c759"
    readonly property color red: "#ff3b30"
    readonly property color orange: mono ? dark : "#ff9500"
    readonly property color blue: mono ? dark : "#007aff"
    readonly property color indigo: mono ? dark : "#5856d6"
    readonly property color pink: mono ? dark : "#ff2d55"
    readonly property color purple: mono ? dark : "#af52de"
    readonly property color teal: mono ? dark : "#30b0c7"
    readonly property color brand: mono ? dark : red      // the Calendar's colour (today, the + button)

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
