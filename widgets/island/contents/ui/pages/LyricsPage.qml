import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../parts"
import "../theme"

// LyricsPage: synced lines, current one bold and a third of the way down; click a line to jump there.
Item {
    id: page
    required property var lyrics
    required property var media

    Component.onCompleted: media.tracking = true
    Component.onDestruction: media.tracking = false
    onVisibleChanged: media.tracking = visible

    ListView {
        id: list
        anchors.fill: parent
        anchors.rightMargin: 40
        clip: true
        visible: page.lyrics.status === "ready"
        model: page.lyrics.lines
        interactive: false
        spacing: 4
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: height / 3 - 12
        preferredHighlightEnd: height / 3 + 12
        highlightMoveDuration: 320
        currentIndex: Math.max(0, page.lyrics.currentIndex)

        delegate: Text {
            id: line
            required property var modelData
            required property int index
            readonly property int dist: Math.abs(index - page.lyrics.currentIndex)
            width: list.width
            text: modelData.text || "♪"
            wrapMode: Text.Wrap
            font.pixelSize: Look.fs(dist === 0 ? 18 : 14)
            font.weight: dist === 0 ? Font.Bold : Font.Medium
            color: Look.text
            opacity: dist === 0 ? 1 : dist === 1 ? 0.55 : dist === 2 ? 0.35 : 0.2
            Behavior on opacity { NumberAnimation { duration: Look.fadeIn } }
            MouseArea {
                anchors.fill: parent
                enabled: page.media.canSeek
                cursorShape: Qt.PointingHandCursor
                onClicked: page.media.seekTo(line.modelData.tMs - page.lyrics.offsetMs)
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: page.lyrics.status !== "ready"
        text: ({ loading: "Searching for lyrics…", none: "No synced lyrics for this song",
                 error: "Lyrics unavailable" })[page.lyrics.status] || "Nothing playing"
        font.pixelSize: Look.fs(14); font.weight: Font.Medium
        color: Look.text2
    }

    // Timing nudge, top right.
    Column {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        visible: page.lyrics.status === "ready"
        IconButton { size: 26; iconSize: 12; icon: "list-add-symbolic"; iconColor: Look.text2; onClicked: page.lyrics.offsetMs += 500 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (page.lyrics.offsetMs > 0 ? "+" : "") + (page.lyrics.offsetMs / 1000).toFixed(1)
            font.pixelSize: Look.fs(10); font.weight: Font.DemiBold; font.features: Look.tnum
            color: Look.text3
        }
        IconButton { size: 26; iconSize: 12; icon: "list-remove-symbolic"; iconColor: Look.text2; onClicked: page.lyrics.offsetMs -= 500 }
    }
}
