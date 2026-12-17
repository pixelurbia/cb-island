import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "../parts"
import "../theme"

// NotificationsPage: header with count, Do Not Disturb and Clear All; cards for each notification.
Item {
    id: page
    required property var notify

    function ago(d) {
        if (!d) return ""
        var mins = Math.floor((Date.now() - d.getTime()) / 60000)
        if (mins < 1) return "now"
        if (mins < 60) return mins + "m"
        if (mins < 1440) return Math.floor(mins / 60) + "h"
        return Qt.formatDate(d, "d MMM")
    }

    RowLayout {
        id: head
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 26
        spacing: 8
        Text {
            text: "Notifications"
            font.pixelSize: Look.fs(15); font.weight: Font.DemiBold
            color: Look.text
        }
        Text {
            visible: page.notify.count > 0
            text: page.notify.count
            font.pixelSize: Look.fs(13); font.weight: Font.DemiBold; font.features: Look.tnum
            color: Look.text3
        }
        Item { Layout.fillWidth: true }
        PillButton {
            text: page.notify.dnd ? "Do Not Disturb" : ""
            icon: page.notify.dnd ? "notifications-disabled-symbolic" : "notifications-symbolic"
            primary: page.notify.dnd
            accent: Look.indigo
            onClicked: page.notify.toggleDnd()
        }
        PillButton {
            visible: page.notify.count > 0
            text: "Clear All"
            onClicked: page.notify.clearAll()
        }
    }

    ListView {
        id: list
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: head.bottom; anchors.topMargin: 10; anchors.bottom: parent.bottom
        clip: true
        spacing: 6
        model: page.notify.recent
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: card
            required property var modelData
            width: list.width
            height: 52
            radius: Look.radiusCard
            color: cardArea.containsMouse ? Look.surface2 : Look.surface1
            Behavior on color { ColorAnimation { duration: Look.quick } }

            MouseArea {
                id: cardArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.notify.invokeDefault(card.modelData.id)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 8
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                    radius: Look.radiusTile
                    color: Look.island
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20; height: 20
                        source: card.modelData.appIcon
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            Layout.fillWidth: true
                            text: Look.plain(card.modelData.summary) || card.modelData.appName
                            textFormat: Text.PlainText
                            font.pixelSize: Look.fs(13); font.weight: Font.DemiBold
                            color: Look.text
                            elide: Text.ElideRight; maximumLineCount: 1
                        }
                        Text {
                            text: page.ago(card.modelData.created)
                            font.pixelSize: Look.fs(11); font.features: Look.tnum
                            color: Look.text3
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: Look.plain(card.modelData.body)
                        textFormat: Text.PlainText
                        font.pixelSize: Look.fs(12)
                        color: Look.text2
                        elide: Text.ElideRight; maximumLineCount: 1
                    }
                }
                // The notification's buttons (e.g. a Claude Code approval: Allow / Deny / Ask in terminal).
                Row {
                    readonly property var acts: (Plasmoid.configuration.notificationButtons
                        || (card.modelData.appName === "Claude Code" && Plasmoid.configuration.claudeApprovals))
                        ? (card.modelData.actions || []) : []
                    visible: acts.length > 0
                    spacing: 6
                    Repeater {
                        model: parent.acts.slice(0, 3)
                        PillButton {
                            required property var modelData
                            required property int index
                            text: modelData.label
                            primary: index === 0
                            onClicked: page.notify.invokeAction(card.modelData.id, modelData.name)
                        }
                    }
                }
                IconButton {
                    size: 24; iconSize: 12
                    icon: "window-close-symbolic"
                    iconColor: Look.text3
                    onClicked: page.notify.dismiss(card.modelData.id)
                }
            }
        }
    }

    Column {
        anchors.centerIn: list
        spacing: 8
        visible: page.notify.count === 0
        Kirigami.Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 30; height: 30
            source: page.notify.dnd ? "notifications-disabled-symbolic" : "notifications-symbolic"
            isMask: true
            color: Look.text3
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No notifications"
            font.pixelSize: Look.fs(14); font.weight: Font.Medium
            color: Look.text2
        }
    }
}
