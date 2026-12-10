import QtQuick
import org.cbmonitor.blur

// LiveBlur: real blur of whatever is behind `target` (windows included), drawn by KWin.
// Needs the org.cbmonitor.blur plugin (island/blur/). Loaded through a Loader, so when the
// plugin isn't installed this file simply fails to load and the wallpaper glass is used instead.
Item {
    id: live
    property Item target: null
    property real radius: 0
    property bool active: true
    readonly property bool available: blur.available

    BlurBehind {
        id: blur
        target: live.target
        radius: live.radius
        enabled: live.active
    }
}
