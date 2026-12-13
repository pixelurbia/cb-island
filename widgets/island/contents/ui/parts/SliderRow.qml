import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../theme"

// SliderRow: icon, name, a draggable level bar and the value, for the Controls tab.
// Drags are coalesced: `committed` fires at most every 60 ms with the latest value.
RowLayout {
    id: row
    property string icon: ""
    property string label: ""
    property real value: 0                 // 0..1 (from the system)
    property bool muted: false
    property bool canMute: false
    signal committed(real value)
    signal muteToggled()

    property real pending: -1
    readonly property real shown: pending >= 0 ? pending : value

    spacing: 10
    Layout.fillWidth: true
    implicitHeight: 26

    Item {
        implicitWidth: 18; implicitHeight: 18
        Kirigami.Icon {
            anchors.fill: parent
            source: row.icon
            color: row.muted ? Look.text3 : Look.text2
            isMask: true
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            enabled: row.canMute
            cursorShape: row.canMute ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: row.muteToggled()
        }
    }
    Text {
        Layout.preferredWidth: 130
        text: row.label
        color: row.muted ? Look.text3 : Look.text
        font.pixelSize: Look.fs(11); font.weight: Font.Medium
        elide: Text.ElideRight
    }
    LevelBar {
        Layout.fillWidth: true
        interactive: true
        value: row.shown
        fill: row.muted ? Look.text3 : Look.dark
        onMoved: function (v) { row.pending = v; if (!flush.running) flush.start() }
    }
    Text {
        Layout.preferredWidth: 34
        horizontalAlignment: Text.AlignRight
        text: row.muted ? "off" : Math.round(row.shown * 100) + "%"
        color: Look.text2
        font.pixelSize: Look.fs(10); font.features: Look.tnum
    }
    Timer {
        id: flush
        interval: 60
        onTriggered: {
            if (row.pending >= 0) row.committed(row.pending)
            release.restart()
        }
    }
    // Keep showing the dragged value until the system has caught up.
    Timer { id: release; interval: 400; onTriggered: row.pending = -1 }
}
