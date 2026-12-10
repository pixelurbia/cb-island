// VolumeAdapter - bridges Vol.PreferredDevice.sink to QML-friendly properties
// with coalesced change emission and local-change suppression.
import QtQuick
import org.kde.plasma.private.volume as Vol

Item {
    id: vol
    visible: false
    width: 0
    height: 0

    readonly property var sink: Vol.PreferredDevice.sink
    readonly property bool available: sink !== null && sink !== undefined
    readonly property int percent: available ? Math.round(sink.volume / 65536 * 100) : 0
    readonly property bool muted: available ? sink.muted : false
    readonly property string deviceName: available ? sink.description : ""

    property double startedAt: Date.now()
    property double lastLocal: 0

    signal changedByUser(int percent, bool muted)

    Timer {
        id: changeTimer
        interval: 120
        repeat: false
        running: false
        onTriggered: {
            var elapsed = Date.now() - vol.startedAt
            // Skip start-up noise and changes this widget made itself.
            if (elapsed >= 2000 && Date.now() - vol.lastLocal > 800) {
                vol.changedByUser(vol.percent, vol.muted)
            }
        }
    }

    Connections {
        target: vol.sink
        ignoreUnknownSignals: true

        function onVolumeChanged() {
            changeTimer.restart()
        }

        function onMutedChanged() {
            changeTimer.restart()
        }
    }

    function setPercent(p) {
        vol.lastLocal = Date.now()
        if (vol.available) {
            vol.sink.volume = Math.round(Math.max(0, Math.min(150, p)) / 100 * 65536)
        }
    }

    function toggleMute() {
        vol.lastLocal = Date.now()
        if (vol.available) {
            vol.sink.muted = !vol.sink.muted
        }
    }
}
