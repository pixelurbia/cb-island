import QtQuick
import "../theme"

// LevelBar: Isle's thin rounded progress/level bar. Optional click/drag to set a value.
Item {
    id: bar
    property real value: 0              // 0..1
    property color fill: Look.text
    property color trackColor: Look.track
    property real thickness: 5
    property bool interactive: false
    signal moved(real value)            // emitted while dragging/clicking when interactive

    implicitHeight: Math.max(thickness, 14)
    implicitWidth: 120

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: bar.thickness
        radius: height / 2
        color: bar.trackColor
        Rectangle {
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, bar.value)))
            height: parent.height
            radius: height / 2
            color: bar.fill
            visible: bar.value > 0.001
            Behavior on width { enabled: !area.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }
    Rectangle {   // knob, only on hover/drag
        visible: bar.interactive && (area.containsMouse || area.pressed)
        width: 12; height: 12; radius: 6
        color: bar.fill
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(parent.width - width, parent.width * bar.value - width / 2))
    }
    MouseArea {
        id: area
        enabled: bar.interactive
        anchors.fill: parent
        anchors.topMargin: -4; anchors.bottomMargin: -4
        hoverEnabled: true
        cursorShape: bar.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        function emitAt(x) { bar.moved(Math.max(0, Math.min(1, x / width))) }
        onPressed: function(m) { emitAt(m.x) }
        onPositionChanged: function(m) { if (pressed) emitAt(m.x) }
    }
}
