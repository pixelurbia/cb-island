import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Helper: runs contents/code/island-helper.py and hands its JSON to a callback.
//   helper.run(["usage"], function (json) { ... })
Item {
    id: helper
    visible: false; width: 0; height: 0

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../../code/island-helper.py").toString().replace(/^file:\/\//, ""))
    property var pending: ({})
    property int serial: 0

    function quote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    function run(args, callback) {
        // A serial number makes each command unique, so two identical runs don't merge.
        var cmd = "python3 -I " + quote(script) + " " + args.map(quote).join(" ") + " #" + (++serial)
        pending[cmd] = callback
        exec.connectSource(cmd)
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            var cb = helper.pending[source]
            delete helper.pending[source]
            exec.disconnectSource(source)
            if (!cb) return
            var parsed = null
            if (data["exit code"] === 127)
                parsed = { error: "python3 isn't installed; the island needs it for calendar and usage" }
            else
                try { parsed = JSON.parse(data.stdout) } catch (e) { parsed = { error: (data.stderr || String(e)).slice(0, 300) } }
            cb(parsed)
        }
    }
}
