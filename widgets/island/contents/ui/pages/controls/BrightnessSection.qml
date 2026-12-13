import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.brightnesscontrolplugin as B
import "../../parts"

// One brightness slider per monitor that supports it (laptop panels, and DDC/CI monitors).
ColumnLayout {
    id: sec
    spacing: 4
    B.ScreenBrightnessControl { id: sb }
    readonly property bool supported: sb.isBrightnessAvailable && rows.count > 0
    Repeater {
        id: rows
        model: sb.displays
        delegate: SliderRow {
            required property var model
            icon: "brightness-high-symbolic"
            label: model.label || model.displayName
            value: model.maxBrightness > 0 ? model.brightness / model.maxBrightness : 0
            onCommitted: function (v) { sb.setBrightness(model.displayName, Math.round(v * model.maxBrightness)) }
        }
    }
}
