import QtQuick
import "../../adapters"
import "../../parts"

// Desktop icons: hide or show the icons on the desktop (your ~/Desktop folder is untouched).
// Uses CB Monitor's own icon hiding while its theme is on (island-helper.py desktop-icons).
ControlTile {
    id: tile
    property bool hidden: false
    property bool busy: false
    supported: false            // shown once the helper says the desktop has icons to hide
    icon: hidden ? "view-hidden" : "user-desktop-symbolic"
    label: "Desktop icons"
    on: !hidden
    detail: busy ? "…" : hidden ? "Hidden" : "Shown"
    Helper { id: helper }
    function apply(r) {
        tile.busy = false
        if (!r || r.error) { if (r && r.supported === false) tile.supported = false; return }
        tile.supported = true
        tile.hidden = r.hidden
    }
    Component.onCompleted: helper.run(["desktop-icons", "status"], apply)
    onToggled: {
        if (busy) return
        busy = true
        hidden = !hidden          // show the change at once; the answer corrects it if it failed
        helper.run(["desktop-icons", hidden ? "hide" : "show"], apply)
    }
}
