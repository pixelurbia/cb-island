import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../parts"
import "../theme"

// MediaPage: cover, title/artist, a scrubber you can drag, transport and a volume row.
Item {
    id: page
    required property var media
    property var volume: null

    Component.onCompleted: media.tracking = true
    Component.onDestruction: media.tracking = false
    onVisibleChanged: media.tracking = visible

    function fmt(ms) {
        var s = Math.max(0, Math.floor(ms / 1000))
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60
        return (h > 0 ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + r).slice(-2)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 18
        visible: page.media.hasPlayer

        // Cover art: a square as tall as the page, with real rounded corners.
        Item {
            Layout.fillHeight: true
            Layout.preferredWidth: height
            Kirigami.ShadowedImage {
                id: cover
                anchors.fill: parent
                radius: 16
                color: Look.surface1
                source: page.media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                shadow.size: 14
                shadow.yOffset: 4
                shadow.color: Qt.rgba(0, 0, 0, 0.18)
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.06)
            }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 44; height: 44
                visible: cover.status !== Image.Ready
                source: "emblem-music-symbolic"; isMask: true
                color: Look.text3
            }
        }

        // Everything on the right shares one left edge.
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                Layout.topMargin: 4
                text: page.media.title || "Unknown track"
                font.pixelSize: Look.fs(18); font.weight: Font.DemiBold; font.letterSpacing: -0.2
                color: Look.text
                elide: Text.ElideRight; maximumLineCount: 1
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 2
                text: [page.media.artist, page.media.album].filter(function (x) { return !!x }).join(" — ")
                font.pixelSize: Look.fs(13)
                color: Look.text2
                elide: Text.ElideRight; maximumLineCount: 1
                textFormat: Text.PlainText
            }

            Item { Layout.fillHeight: true }

            // Scrubber, times underneath at each end.
            LevelBar {
                Layout.fillWidth: true
                thickness: 5
                interactive: page.media.canSeek
                value: page.media.lengthMs > 0 ? page.media.positionMs / page.media.lengthMs : 0
                onMoved: function(v) { page.media.seekTo(v * page.media.lengthMs) }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Text {
                    text: page.fmt(page.media.positionMs)
                    font.pixelSize: Look.fs(11); font.weight: Font.Medium; font.features: Look.tnum
                    color: Look.text2
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "-" + page.fmt(Math.max(0, page.media.lengthMs - page.media.positionMs))
                    font.pixelSize: Look.fs(11); font.weight: Font.Medium; font.features: Look.tnum
                    color: Look.text2
                }
            }

            Item { Layout.preferredHeight: 6 }

            // Transport centred in the column; volume pinned right, same baseline.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 44

                Row {
                    anchors.centerIn: parent
                    spacing: 18
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "media-skip-backward-symbolic"; size: 36; iconSize: 18
                        enabled: page.media.canPrev
                        onClicked: page.media.prev()
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: page.media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        size: 44; iconSize: 20; filled: true
                        onClicked: page.media.toggle()
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "media-skip-forward-symbolic"; size: 36; iconSize: 18
                        enabled: page.media.canNext
                        onClicked: page.media.next()
                    }
                }

                Row {
                    visible: page.volume !== null && page.volume.available
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 26; iconSize: 15
                        icon: !page.volume || page.volume.muted || page.volume.percent === 0 ? "audio-volume-muted-symbolic"
                              : page.volume.percent < 40 ? "audio-volume-low-symbolic"
                              : page.volume.percent < 80 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic"
                        iconColor: Look.text2
                        onClicked: page.volume.toggleMute()
                    }
                    LevelBar {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 64
                        thickness: 4
                        interactive: true
                        fill: page.volume && page.volume.muted ? Look.text3 : Look.text
                        value: page.volume ? Math.min(1, page.volume.percent / 100) : 0
                        onMoved: function(v) { page.volume.setPercent(Math.round(v * 100)) }
                    }
                }
            }
        }
    }

    // Nothing playing.
    Column {
        anchors.centerIn: parent
        spacing: 8
        visible: !page.media.hasPlayer
        Kirigami.Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 32; height: 32
            source: "emblem-music-symbolic"; isMask: true
            color: Look.text3
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Nothing playing"
            font.pixelSize: Look.fs(14); font.weight: Font.Medium
            color: Look.text2
        }
    }
}
