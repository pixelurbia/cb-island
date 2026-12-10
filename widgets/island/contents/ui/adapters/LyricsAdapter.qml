import QtQuick
import org.kde.plasma.plasmoid
import "../js/lrc.js" as Lrc

Item {
    id: lyrics
    visible: false
    width: 0
    height: 0

    property var media: null
    readonly property bool lyricsOn: Plasmoid.configuration.lyricsEnabled
    property var lines: []
    property string status: "idle"
    property int offsetMs: 0
    property var cache: ({})
    property string currentKey: ""

    readonly property int currentIndex: Lrc.findCurrentLine(lines, media ? media.positionMs : 0, offsetMs)

    function fetch() {
        if (!lyricsOn || !media || !media.hasPlayer || !media.title) {
            lines = []
            status = "idle"
            return
        }

        var artist = media.artist || ""
        var title = media.title || ""
        var album = media.album || ""
        var key = artist + "|" + title + "|" + album

        if (key !== currentKey) {
            currentKey = key
        }

        if (key in cache) {
            var cached = cache[key]
            lines = cached.lines
            status = cached.status
            return
        }

        lines = []
        status = "loading"

        var url = "https://lrclib.net/api/get?artist_name="
            + encodeURIComponent(artist)
            + "&track_name=" + encodeURIComponent(title)
            + "&album_name=" + encodeURIComponent(album)
            + "&duration=" + Math.round(media.lengthMs / 1000)

        var xhr = new XMLHttpRequest()
        xhr.timeout = 5000

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.Done) return
            if (key !== currentKey) return

            if (xhr.status === 200) {
                try {
                    var data = JSON.parse(xhr.responseText)
                    if (data.syncedLyrics && data.syncedLyrics.length > 0) {
                        lines = Lrc.parseLRC(data.syncedLyrics)
                        status = "ready"
                    } else {
                        status = "none"
                    }
                } catch(e) {
                    status = "error"
                }
            } else if (xhr.status === 404) {
                status = "none"
            } else {
                status = "error"
            }

            if (status !== "error")   // errors are retried next time the song comes up
                cache[key] = { lines: lines, status: status }
        }

        xhr.ontimeout = function() {
            if (key !== currentKey) return
            status = "error"
        }

        xhr.open("GET", url)
        xhr.send()
    }

    Timer {
        id: fetchTimer
        interval: 600
        repeat: false
        running: false
        onTriggered: lyrics.fetch()
    }

    function scheduleFetch() {
        fetchTimer.start()
    }

    Connections {
        target: lyrics.media
        ignoreUnknownSignals: true

        function onTitleChanged() {
            lyrics.scheduleFetch()
        }

    }

    onMediaChanged: lyrics.scheduleFetch()

    onLyricsOnChanged: {
        if (lyricsOn) {
            lyrics.scheduleFetch()
        } else {
            lines = []
            status = "idle"
        }
    }

    Component.onCompleted: {
        lyrics.scheduleFetch()
    }
}
