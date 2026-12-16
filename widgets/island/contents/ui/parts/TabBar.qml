import QtQuick
import org.kde.kirigami as Kirigami
import "../theme"

// TabBar: Isle-style header tabs. Each tab is an icon; the open one grows a pill with its name.
// model: [{ id, icon, label, badge }]
Row {
    id: tabs
    property var model: []
    property string current: ""
    property bool colorful: true      // each tab gets its own accent (Isle-style flair)
    signal picked(string id)
    spacing: 2

    Repeater {
        model: tabs.model
        Item {
            id: tab
            required property var modelData
            readonly property bool open: modelData.id === tabs.current
            readonly property color accent: tabs.colorful && modelData.accent ? modelData.accent : Look.text
            // Glass themes: Prism tints the open tab with its accent; Halo makes it a white chip.
            readonly property color chipText: Look.halo ? "#18213a" : Look.text
            height: 26
            width: open ? label.implicitWidth + 20 + 16 + 6 : 32
            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: tab.open ? (Look.prism ? Look.alpha(Look.pageAccent, 0.20)
                                   : Look.halo ? "#eef3fc"
                                   : tabs.colorful ? Qt.rgba(tab.accent.r, tab.accent.g, tab.accent.b, 0.16) : Look.surface2)
                                : (area.containsMouse ? Look.hover : "transparent")
                // Themes outline the open tab (a frosted pill).
                border.width: tab.open && Look.mono && !Look.halo ? 1 : 0
                border.color: Look.prism ? Look.alpha(Look.pageAccent, 0.55) : Look.alpha(Look.text, Look.light ? 0.07 : 0.16)
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Row {
                anchors.centerIn: parent
                spacing: 6
                Kirigami.Icon {
                    width: 16; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    source: tab.modelData.icon; isMask: true
                    color: tabs.colorful ? tab.accent : (tab.open ? (Look.prism ? Look.pageAccent : tab.chipText) : Look.text2)
                    opacity: tab.open || !tabs.colorful ? 1 : 0.7
                }
                Text {
                    id: label
                    visible: tab.open
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.modelData.label
                    font.pixelSize: Look.fs(13); font.weight: Font.DemiBold
                    color: tab.chipText
                }
            }
            Rectangle {   // unseen badge (red dot)
                visible: !!tab.modelData.badge && !tab.open
                width: 7; height: 7; radius: 3.5
                color: Look.red
                anchors.right: parent.right; anchors.top: parent.top
                anchors.rightMargin: 5; anchors.topMargin: 4
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tabs.picked(tab.modelData.id)
            }
        }
    }
}
