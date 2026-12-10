import QtQuick
import "../theme"

// MusicBars: four little bars that dance while music plays and rest when paused.
Row {
    id: bars
    property bool playing: false
    property color color: Look.text
    property real barHeight: 14
    spacing: 2
    height: barHeight

    Repeater {
        model: 4
        Rectangle {
            id: b
            required property int index
            width: 3; radius: 1.5
            color: bars.color
            anchors.bottom: parent.bottom
            height: bars.barHeight * 0.3
            SequentialAnimation on height {
                running: bars.playing && bars.visible
                loops: Animation.Infinite
                NumberAnimation { to: bars.barHeight * [0.9, 0.6, 1.0, 0.7][b.index]; duration: [380, 300, 420, 340][b.index]; easing.type: Easing.InOutSine }
                NumberAnimation { to: bars.barHeight * [0.35, 0.8, 0.4, 0.3][b.index]; duration: [340, 360, 300, 400][b.index]; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) b.height = bars.barHeight * 0.3
            }
        }
    }
}
