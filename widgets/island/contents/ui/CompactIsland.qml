import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "parts"
import "theme"

// CompactIsland: the white pill in the top panel (Isle's closed island, light).
// Clock in the middle, one live sign on each side:
//   left  = cover art while music plays, else a timer ring, else a dot for unseen notifications
//   right = music bars while playing, else a moon for Do Not Disturb
// Left click opens the island, middle click plays/pauses.

Item {
    id: pill

    signal clicked()
    property bool expanded: false
    property var media: null
    property var notify: null
    property var timer: null
    property int glassStyle: 0          // 0 solid, 1 frosted, 2 clear (same as the island)
    property string wallpaper: ""
    readonly property bool liveBlur: liveLoader.status === Loader.Ready && liveLoader.item.available
    readonly property bool glass: glassStyle > 0 && (liveBlur || wallpaper.length > 0)
    Loader {
        id: liveLoader
        active: pill.glassStyle > 0
        source: "parts/LiveBlur.qml"
        onLoaded: { item.target = shape; item.radius = Qt.binding(function () { return shape.radius }) }
    }
    property date now: new Date()

    readonly property bool playing: media !== null && media.hasPlayer && media.playing
    readonly property bool timing: timer !== null && timer.remainingMs > 0
    readonly property bool unseen: notify !== null && notify.count > 0 && !notify.dnd
    readonly property bool hasMedia: media !== null && media.hasPlayer
    readonly property bool leftSign: hasMedia || timing || unseen
    readonly property bool rightSign: playing || (notify !== null && notify.dnd)

    implicitWidth: Math.max(118, row.implicitWidth + 26)
    implicitHeight: 30
    Layout.minimumWidth: implicitWidth
    Layout.preferredWidth: implicitWidth
    Layout.fillHeight: true
    Behavior on implicitWidth { SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.4 } }

    // Tick on the minute boundary only.
    Timer {
        running: true; repeat: false
        interval: 60000 - new Date().getSeconds() * 1000
        onTriggered: { pill.now = new Date(); interval = 60000 - pill.now.getSeconds() * 1000; start() }
    }

    // Whole-pill click (opens the island). Declared first so the play button sits above it.
    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onClicked: function(m) {
            if (m.button === Qt.MiddleButton) { if (pill.media && pill.media.hasPlayer) pill.media.toggle() }
            else pill.clicked()
        }
    }

    GlassFill {
        anchors.fill: shape
        visible: pill.glass && !pill.liveBlur
        wallpaper: pill.wallpaper
        radius: shape.radius
        bleed: 24
        blurMax: 48
        scale: shape.scale
    }

    Rectangle {
        id: shape
        anchors.centerIn: parent
        width: parent.width
        height: Math.min(parent.height - 6, 30)
        radius: height / 2
        // Same veil as the island: solid white, or milky over the glass.
        color: !pill.glass ? Look.island
             : pill.glassStyle === 1 ? Qt.rgba(1, 1, 1, 0.50) : Qt.rgba(1, 1, 1, 0.26)
        border.width: 1
        border.color: pill.glass ? Qt.rgba(0, 0, 0, 0.10) : Look.hairline
        scale: area.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Look.quick } }

        // Top sheen and bright inner rim, as on the island.
        Rectangle {
            visible: pill.glass
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: parent.height * 0.55
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.40) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {
            visible: pill.glass
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.85)
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8

            // ---- play / pause ----
            Item {
                visible: pill.hasMedia
                width: 18; height: 18
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.centerIn: parent
                    width: 22; height: 22; radius: 11
                    color: playArea.pressed ? Look.press : playArea.containsMouse ? Look.hover : "transparent"
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 14; height: 14
                    source: pill.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                    isMask: true
                    color: Look.text
                }
                MouseArea {
                    id: playArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pill.media.toggle()
                }
            }

            // ---- left sign ----
            Item {
                visible: pill.leftSign
                width: 18; height: 18
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.fill: parent
                    visible: pill.hasMedia
                    opacity: pill.playing ? 1 : 0.55
                    radius: 5
                    color: Look.surface2
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: pill.hasMedia ? pill.media.artUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 64; sourceSize.height: 64
                    }
                }
                Ring {
                    anchors.fill: parent
                    visible: !pill.hasMedia && pill.timing
                    lineWidth: 2.5
                    color: pill.timer && pill.timer.phase === "break" ? Look.green : Look.text
                    value: pill.timer && pill.timer.durationMs > 0 ? pill.timer.remainingMs / pill.timer.durationMs : 0
                }
                Rectangle {
                    anchors.centerIn: parent
                    visible: !pill.hasMedia && !pill.timing && pill.unseen
                    width: 7; height: 7; radius: 3.5
                    color: Look.text
                }
            }

            // ---- clock ----
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(pill.now, Qt.locale().timeFormat(Locale.ShortFormat))
                font.pixelSize: 15; font.weight: Font.Normal; font.letterSpacing: -0.2
                font.features: Look.tnum
                color: Look.text
            }

            // ---- right sign ----
            Item {
                visible: pill.rightSign
                width: 18; height: 18
                anchors.verticalCenter: parent.verticalCenter
                MusicBars {
                    anchors.centerIn: parent
                    visible: pill.playing
                    playing: pill.playing
                    barHeight: 12
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    visible: !pill.playing
                    width: 14; height: 14
                    source: "notifications-disabled-symbolic"; isMask: true
                    color: Look.indigo
                }
            }
        }
    }

}
