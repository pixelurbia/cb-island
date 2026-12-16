import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../theme"

// ControlTile: an on/off tile for the Controls tab (filled with the accent when on).
Rectangle {
    id: tile
    property string icon: ""
    property string label: ""
    property string detail: ""
    property bool on: false
    property bool supported: true       // false = this PC doesn't have it; the tab hides the tile
    signal toggled()

    implicitHeight: 46
    radius: Look.radiusCard
    color: on ? Look.dark : area.pressed ? Look.surface3 : area.containsMouse ? Qt.tint(Look.surface2, Look.hover) : Look.surface2
    border.width: Look.panes && !on ? 1 : 0
    border.color: Look.paneEdge
    Behavior on color { ColorAnimation { duration: Look.quick } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12; anchors.rightMargin: 10
        spacing: 9
        Kirigami.Icon {
            source: tile.icon
            implicitWidth: 18; implicitHeight: 18
            color: tile.on ? Look.inverse : Look.text
            isMask: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: tile.label
                color: tile.on ? Look.inverse : Look.text
                font.pixelSize: Look.fs(12); font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: tile.detail
                color: tile.on ? Qt.rgba(Look.inverse.r, Look.inverse.g, Look.inverse.b, 0.7) : Look.text2
                font.pixelSize: Look.fs(10)
                elide: Text.ElideRight
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.toggled()
    }
}
