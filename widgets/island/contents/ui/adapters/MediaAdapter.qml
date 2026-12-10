import QtQuick
import org.kde.plasma.private.mpris as Mpris

// MediaAdapter — wraps the private MPRIS model to expose media state
// to the rest of the island. Position polling is gated behind `tracking`
// so it only runs while the media page is visible and playing.

Item {
    id: adapter
    visible: false
    width: 0
    height: 0

    Mpris.Mpris2Model { id: mpris }

    readonly property var player: mpris.currentPlayer

    readonly property bool hasPlayer: !!player
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property string title: player ? player.track : ""
    readonly property string artist: player ? player.artist : ""
    readonly property string album: player ? player.album : ""
    readonly property string artUrl: player ? player.artUrl : ""
    readonly property string playerName: player ? player.identity : ""
    readonly property real lengthMs: player ? player.length / 1000 : 0
    readonly property bool canPrev: player ? player.canGoPrevious : false
    readonly property bool canNext: player ? player.canGoNext : false
    readonly property bool canSeek: player ? player.canSeek : false

    property real positionMs: 0
    property bool tracking: false
    property double lastLocalAction: 0
    property string _prevTitle: ""

    Timer {
        interval: 1000
        repeat: true
        running: adapter.tracking && adapter.playing
        onTriggered: {
            if (!adapter.player) return
            player.updatePosition()
            adapter.positionMs = player.position / 1000
        }
    }

    Connections {
        target: adapter.player
        ignoreUnknownSignals: true

        function onTrackChanged() {
            // The title/artist/art bindings and the player's other fields update a moment after
            // this signal, so reading them now gave the previous song. Settle first.
            adapter._localAtChange = Date.now() - adapter.lastLocalAction < 2000
            trackSettle.restart()
            adapter.positionMs = player.position / 1000
        }

        function onPositionChanged() {
            if (adapter.tracking) {
                adapter.positionMs = player.position / 1000
            }
        }
    }

    property bool _localAtChange: false
    Timer {
        id: trackSettle
        interval: 400
        onTriggered: {
            var now = adapter.player ? adapter.player.track : ""
            if (now !== "" && now !== adapter._prevTitle && !adapter._localAtChange)
                adapter.trackChangedExternally()
            adapter._prevTitle = now
        }
    }

    signal trackChangedExternally()

    // New player selected: start its position fresh.
    onPlayerChanged: positionMs = player ? player.position / 1000 : 0

    function toggle() {
        if (!hasPlayer) return
        player.PlayPause()
    }

    function next() {
        if (!hasPlayer) return
        adapter.lastLocalAction = Date.now()
        player.Next()
    }

    function prev() {
        if (!hasPlayer) return
        adapter.lastLocalAction = Date.now()
        player.Previous()
    }

    function seekTo(ms) {
        if (!canSeek) return
        player.Seek((ms - positionMs) * 1000)
        adapter.positionMs = ms
    }
}
