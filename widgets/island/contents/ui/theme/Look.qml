pragma Singleton
import QtQuick

// Look: the island's light look, adapted from Isle's dark palette.
// Every colour, size and timing used by the island comes from here.

QtObject {
    // ---- surfaces ----
    readonly property color island: "#ffffff"
    // Glass look on: cards, chips and fields become translucent frosted panes instead of grey.
    // Set from main.qml.
    property bool glass: false
    readonly property color surface1: glass ? Qt.rgba(1, 1, 1, 0.42) : "#f2f2f7"     // cards, rows, fields
    readonly property color surface2: glass ? Qt.rgba(1, 1, 1, 0.62) : "#e5e5ea"     // tiles, pressed rows, open tab
    readonly property color surface3: glass ? Qt.rgba(1, 1, 1, 0.75) : "#d1d1d6"     // dividers you can see
    readonly property color paneEdge: glass ? Qt.rgba(1, 1, 1, 0.70) : "transparent"  // bright rim on glass panes
    readonly property color hairline: Qt.rgba(0, 0, 0, 0.08)
    readonly property color hover: Qt.rgba(0, 0, 0, 0.05)
    readonly property color press: Qt.rgba(0, 0, 0, 0.09)
    readonly property color track: Qt.rgba(0, 0, 0, 0.10)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.22)

    // ---- text ----
    readonly property color text: "#1c1c1e"
    readonly property color text2: Qt.rgba(0.11, 0.11, 0.12, 0.56)   // secondary
    readonly property color text3: Qt.rgba(0.11, 0.11, 0.12, 0.34)   // tertiary, hints
    readonly property color inverse: "#ffffff"                        // text on a dark/accent fill

    // ---- accents (Apple light-mode values, as Isle uses the dark ones) ----
    readonly property color green: "#34c759"
    readonly property color red: "#ff3b30"
    readonly property color orange: "#ff9500"
    readonly property color blue: "#007aff"
    readonly property color indigo: "#5856d6"
    readonly property color pink: "#ff2d55"
    readonly property color purple: "#af52de"
    readonly property color teal: "#30b0c7"
    readonly property color dark: "#1c1c1e"         // primary buttons (play, start)

    // ---- type ----
    readonly property string font: ""               // empty = the system sans font
    readonly property var tnum: ({ "tnum": 1 })    // tabular numbers for clocks and counters

    // ---- shape ----
    readonly property real radiusIsland: 32
    readonly property real radiusPeek: 26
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
