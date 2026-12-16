import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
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
    signal filesDropped(var urls)
    readonly property bool dropHover: shelfDrop.containsDrag
    readonly property bool hovered: pillHover.hovered
    HoverHandler { id: pillHover }
    property bool expanded: false
    property var media: null
    property var notify: null
    property var timer: null
    property int glassStyle: 0          // 0 solid, 1 frosted, 2 clear (same as the island)
    // Glass: Plasma's own blur behind the pill (the island panel shapes it), under a see-through veil.
    readonly property bool glass: glassStyle > 0
    property date now: new Date()

    readonly property bool playing: media !== null && media.hasPlayer && media.playing
    readonly property bool timing: timer !== null && timer.remainingMs > 0
    readonly property bool unseen: notify !== null && notify.count > 0 && !notify.dnd
    readonly property bool hasMedia: media !== null && media.hasPlayer
    readonly property bool leftSign: hasMedia || timing || unseen
    readonly property bool rightSign: playing || (notify !== null && notify.dnd)

    // Settings → Appearance → Pill size. Content (a playing track, a timer) can make it wider.
    readonly property int setWidth: Math.max(40, Plasmoid.configuration.pillWidth)
    readonly property int setHeight: Math.max(20, Plasmoid.configuration.pillHeight)
    // Settings → Appearance → Pill style: 0 a floating pill, 1 a notch joined to the top of the screen
    // (square top corners, the panel's full height; the island grows out of it).
    readonly property bool notch: Plasmoid.configuration.pillStyle === 1
    clip: notch          // the shape reaches above the top edge so its top corners are cut square
    // Settings → Appearance → Pill text padding.
    readonly property int padL: Math.max(0, Plasmoid.configuration.pillPadLeft)
    readonly property int padR: Math.max(0, Plasmoid.configuration.pillPadRight)
    readonly property int padT: Math.max(0, Plasmoid.configuration.pillPadTop)
    readonly property int padB: Math.max(0, Plasmoid.configuration.pillPadBottom)
    implicitWidth: Math.max(setWidth, row.implicitWidth + padL + padR)
    implicitHeight: setHeight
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


    Rectangle {
        id: shape
        // Notch: as tall as the panel, plus the corner radius above it (cut off), so only the bottom is round.
        readonly property real r: Math.min(Look.radiusPill, (pill.notch ? pill.height : Math.min(pill.height - 6, pill.setHeight)) / 2)
        x: 0
        y: pill.notch ? -r : (parent.height - height) / 2
        width: parent.width
        height: pill.notch ? pill.height + r : Math.min(parent.height - 6, pill.setHeight)
        radius: r
        // Same veil as the island: solid white, or milky over the glass.
        color: !pill.glass ? Look.island
             : Look.liquid ? Look.alpha(Look.island, 0.72)
             : pill.glassStyle === 1 ? Look.alpha(Look.island, Look.veil(0.48)) : Look.alpha(Look.island, Look.veil(0.30))
        border.width: 1
        border.color: pill.glass ? Look.alpha(Look.text, 0.10) : Look.hairline
        scale: area.pressed && !pill.notch ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Look.quick } }

        // Top sheen and bright inner rim, as on the island.
        Rectangle {
            visible: pill.glass
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: parent.height * 0.55
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.40 * Look.sheen) }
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
            border.color: Qt.rgba(1, 1, 1, 0.85 * Look.sheen)
        }
        // Themes: the same drifting colour edge as the island, scaled down for the pill.
        EdgeGlow {
            anchors.fill: parent
            radius: parent.radius
            visible: Look.mono && !Look.halo
            running: visible && Kirigami.Units.longDuration >= 2
            rimWidth: 1.5
            glowWidth: 4
            glowBlur: 14
        }
        HaloEdge {
            anchors.fill: parent
            radius: parent.radius
            visible: Look.halo
            running: visible && Kirigami.Units.longDuration >= 2
        }

        Row {
            id: row
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: (pill.padL - pill.padR) / 2
            anchors.verticalCenterOffset: (pill.notch ? shape.r / 2 : 0) + (pill.padT - pill.padB) / 2
            spacing: Math.max(0, Plasmoid.configuration.pillGap)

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
                font.pixelSize: Look.fsPill(15); font.weight: Font.Normal; font.letterSpacing: -0.2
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


    // Drop files on the pill to put them on the Shelf.
    DropArea {
        id: shelfDrop
        anchors.fill: parent
        onDropped: function (drop) {
            if (drop.hasUrls && drop.urls.length) { pill.filesDropped(drop.urls); drop.accept(Qt.CopyAction) }
        }
    }
}
