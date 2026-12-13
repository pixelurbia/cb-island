import QtQuick
import org.kde.plasma.plasmoid

// LivePreview: makes a settings page show its changes on the island straight away.
// Each change to one of `keys` is written to the widget's settings at once; Apply/OK keeps it
// (the page's saveConfig() calls commit()), Cancel or closing undoes it (revert() on destruction).
QtObject {
    id: lp
    required property var form
    property var keys: []
    property var originals: ({})
    property bool ready: false

    function changed(key) {
        if (!ready || !Plasmoid || !Plasmoid.configuration) return
        if (!originals.hasOwnProperty(key)) originals[key] = Plasmoid.configuration[key]
        Plasmoid.configuration[key] = form["cfg_" + key]
        if (form.configurationChanged) form.configurationChanged()   // keeps Apply enabled
    }
    function commit() { originals = {} }
    function revert() {
        if (!Plasmoid || !Plasmoid.configuration) return
        for (var k in originals) Plasmoid.configuration[k] = originals[k]
        originals = {}
    }

    Component.onCompleted: {
        keys.forEach(function (k) {
            var sig = form["cfg_" + k + "Changed"]
            if (sig) sig.connect(function () { lp.changed(k) })
        })
        ready = true
    }
}
