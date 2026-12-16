import QtQuick
import "../adapters"
import "../theme"

// Spectrum: live levels of what's playing (code/spectrum.py records the output's monitor, not the mic).
// Polls the little local server ~25 times a second while `active`; the server quits by itself when
// the polling stops. If it can't start, the bars fall back to a gentle made-up dance.
Item {
    id: sp
    property bool active: false
    property color color: Look.text
    property int bars: 24
    property real barWidth: 2.5
    property real gap: 1.5
    property var levels: []
    property int port: 0
    property bool failed: false
    property bool starting: false
    property int restarts: 0
    implicitWidth: bars * (barWidth + gap) - gap
    implicitHeight: 22

    Helper { id: helper }
    function start() {
        if (port || failed || starting) return
        if (++restarts > 5) { failed = true; return }      // keeps failing: stop trying
        starting = true
        helper.run(["spectrum"], function (r) {
            sp.starting = false
            if (r && r.port) sp.port = r.port
            else sp.failed = true
        })
    }
    onActiveChanged: if (active) { port = 0; restarts = 0; start() }
    Component.onCompleted: if (active) start()

    Timer {
        interval: 40; repeat: true
        running: sp.active && sp.port > 0
        onTriggered: {
            var x = new XMLHttpRequest()
            x.onreadystatechange = function () {
                if (x.readyState !== XMLHttpRequest.DONE) return
                if (x.status === 200) sp.levels = x.responseText.split(",").map(Number)
                else { sp.port = 0; sp.start() }     // the server quit: start it again
            }
            x.open("GET", "http://127.0.0.1:" + sp.port + "/bands")
            x.send()
        }
    }
    // Fallback: made-up levels so the bars still move.
    property real t: 0
    NumberAnimation on t { running: sp.active && sp.failed; loops: Animation.Infinite; from: 0; to: 100; duration: 100000 }

    Row {
        anchors.bottom: parent.bottom
        spacing: sp.gap
        Repeater {
            model: sp.bars
            Rectangle {
                required property int index
                readonly property real lv: !sp.active ? 0
                                         : sp.failed ? 0.3 + 0.3 * Math.sin(sp.t * 6 + index * 0.7) * Math.sin(sp.t * 2.3 + index * 0.3)
                                         : (sp.levels[index] || 0)
                width: sp.barWidth; radius: width / 2
                height: Math.max(2, sp.height * lv)
                anchors.bottom: parent.bottom
                color: sp.color
                opacity: 0.55 + 0.45 * lv
                Behavior on height { NumberAnimation { duration: 60 } }
            }
        }
    }
}
