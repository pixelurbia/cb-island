import QtQuick
import org.kde.kirigami as Kirigami
import "../theme"

// PillButton: Isle's rounded text button. primary = dark fill, otherwise a light surface.
Item {
    id: btn
    property string text: ""
    property string icon: ""
    property bool primary: false
    property color accent: Look.dark          // fill when primary
    property real pillHeight: 26
    property int pixelSize: 12
    signal clicked()

    implicitHeight: pillHeight
    implicitWidth: row.implicitWidth + (text.length ? 24 : 14)
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: btn.primary ? btn.accent : (area.pressed ? Look.surface3 : area.containsMouse ? Look.surface2 : Look.surface1)
        scale: area.pressed ? 0.96 : 1
        Behavior on color { ColorAnimation { duration: Look.quick } }
        Behavior on scale { NumberAnimation { duration: Look.quick } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Kirigami.Icon {
            visible: btn.icon.length > 0
            width: btn.pixelSize + 2; height: width
            anchors.verticalCenter: parent.verticalCenter
            source: btn.icon; isMask: true
            color: btn.primary ? Look.inverse : Look.text
        }
        Text {
            visible: btn.text.length > 0
            text: btn.text
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: btn.pixelSize; font.weight: Font.DemiBold
            color: btn.primary ? Look.inverse : Look.text
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
