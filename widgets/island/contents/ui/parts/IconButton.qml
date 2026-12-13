import QtQuick
import org.kde.kirigami as Kirigami
import "../theme"

// IconButton: round icon button with a soft hover fill. `filled` makes a dark primary button.
Item {
    id: btn
    property string icon: ""
    property real size: 32
    property real iconSize: Math.round(size * 0.5)
    property bool filled: false
    property color fillColor: Look.dark
    property color iconColor: filled ? Look.inverse : Look.text
    property string tip: ""
    signal clicked()
    readonly property bool hovered: area.containsMouse

    implicitWidth: size; implicitHeight: size
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: btn.filled ? btn.fillColor : (area.pressed ? Look.press : area.containsMouse ? Look.hover : "transparent")
        scale: area.pressed ? 0.94 : 1
        Behavior on color { ColorAnimation { duration: Look.quick } }
        Behavior on scale { NumberAnimation { duration: Look.quick } }
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: btn.iconSize; height: btn.iconSize
        source: btn.icon
        color: btn.iconColor
        isMask: true
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
