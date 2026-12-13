import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.volume as Vol
import "../../parts"
import "../../theme"

// Output device (when there is more than one), its volume, then one slider per app playing sound.
ColumnLayout {
    id: sec
    spacing: 4
    readonly property var sink: Vol.PreferredDevice.sink
    readonly property bool supported: sink !== null && sink !== undefined
    readonly property real normal: 65536

    Vol.SinkModel { id: sinks }
    Vol.SinkInputModel { id: apps }

    // Output devices as chips.
    Flow {
        Layout.fillWidth: true
        visible: sinkChips.count > 1
        spacing: 6
        Repeater {
            id: sinkChips
            model: sinks
            delegate: Rectangle {
                required property var model
                readonly property var dev: model.PulseObject
                readonly property bool current: dev && sec.sink && dev.index === sec.sink.index
                height: 24; radius: 12
                width: chipText.implicitWidth + 20
                color: current ? Look.dark : chipArea.containsMouse ? Look.surface3 : Look.surface2
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: dev ? dev.description : ""
                    color: current ? Look.inverse : Look.text
                    font.pixelSize: Look.fs(10); font.weight: Font.Medium
                    width: Math.min(implicitWidth, 220); elide: Text.ElideRight
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (dev) dev.default = true
                }
            }
        }
    }

    SliderRow {
        visible: sec.supported
        icon: sec.supported && sec.sink.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
        label: sec.supported ? sec.sink.description : ""
        value: sec.supported ? Math.min(1, sec.sink.volume / sec.normal) : 0
        muted: sec.supported && sec.sink.muted
        canMute: true
        onCommitted: function (v) { if (sec.supported) sec.sink.volume = Math.round(v * sec.normal) }
        onMuteToggled: if (sec.supported) sec.sink.muted = !sec.sink.muted
    }

    Repeater {
        model: apps
        delegate: SliderRow {
            required property var model
            readonly property var obj: model.PulseObject
            readonly property var props: model.Properties || {}
            visible: !model.VirtualStream && model.HasVolume
            icon: model.IconName || props["application.icon_name"] || "audio-volume-high-symbolic"
            label: (model.Client && model.Client.name) || props["application.name"] || model.Name
            value: Math.min(1, model.Volume / sec.normal)
            muted: model.Muted
            canMute: true
            onCommitted: function (v) { if (obj) obj.volume = Math.round(v * sec.normal) }
            onMuteToggled: if (obj) obj.muted = !obj.muted
        }
    }
}
