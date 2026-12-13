import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../parts"
import "../theme"

// TodoPage (Reminders): Isle's orange checklist, plus timed reminders.
// Type a task and press Enter. Start it with a time ("14:30 Call Sam") to make a timed reminder.
Item {
    id: page
    property var todo: null
    property var timer: null

    readonly property var timed: timer ? timer.reminders : []
    readonly property var items: todo ? todo.items : []

    RowLayout {
        id: head
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 26
        spacing: 8
        Text {
            text: "Reminders"
            font.pixelSize: Look.fs(15); font.weight: Font.DemiBold
            color: Look.orange
        }
        Text {
            text: page.todo ? page.todo.openCount + page.timed.length : 0
            font.pixelSize: Look.fs(13); font.weight: Font.DemiBold; font.features: Look.tnum
            color: Look.orange
            opacity: 0.7
        }
        Item { Layout.fillWidth: true }
        PillButton {
            visible: page.todo !== null && page.items.some(function (i) { return i.done })
            text: "Clear Done"
            onClicked: page.todo.clearDone()
        }
    }

    // Add line.
    Rectangle {
        id: addLine
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: head.bottom; anchors.topMargin: 8
        height: 32
        radius: height / 2
        color: Look.surface1
        border.width: Look.glass ? 1 : 0
        border.color: Look.paneEdge
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: 4
            spacing: 6
            Kirigami.Icon {
                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                source: "list-add-symbolic"; isMask: true
                color: Look.orange
            }
            QQC2.TextField {
                id: field
                Layout.fillWidth: true
                placeholderText: "New reminder — start with a time like 14:30 for an alert"
                placeholderTextColor: Look.text3
                color: Look.text
                font.pixelSize: Look.fs(13)
                background: null
                leftPadding: 0
                selectionColor: Qt.rgba(1, 0.58, 0, 0.3)
                onAccepted: {
                    var m = text.trim().match(/^([01]?\d|2[0-3])[:.]([0-5]\d)\s+(.+)$/)
                    if (m && page.timer) page.timer.addReminder(("0" + m[1]).slice(-2) + ":" + m[2], m[3])
                    else if (page.todo) page.todo.add(text)
                    text = ""
                }
            }
        }
    }

    ListView {
        id: list
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: addLine.bottom; anchors.topMargin: 6; anchors.bottom: parent.bottom
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        // Timed reminders first (negative index marks them), then the checklist.
        model: page.timed.map(function (r, i) { return { timed: true, index: i, title: r.label, time: r.time, done: false } })
               .concat(page.items.map(function (t, i) { return { timed: false, index: i, title: t.title, done: t.done } }))

        delegate: Item {
            id: row
            required property var modelData
            width: list.width
            height: 34

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2
                spacing: 10

                // Ring checkbox (orange dot when ticked) or a clock badge for timed ones.
                Item {
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    Rectangle {
                        anchors.fill: parent
                        visible: !row.modelData.timed
                        radius: 9
                        color: "transparent"
                        border.width: 1.5
                        border.color: row.modelData.done ? Look.orange : Look.text3
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        Rectangle {
                            anchors.centerIn: parent
                            width: row.modelData.done ? 10 : 0; height: width; radius: width / 2
                            color: Look.orange
                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                        }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.todo.toggle(row.modelData.index)
                        }
                    }
                    Kirigami.Icon {
                        anchors.fill: parent
                        visible: row.modelData.timed
                        source: "alarm-symbolic"; isMask: true
                        color: Look.orange
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: row.modelData.title
                    font.pixelSize: Look.fs(13)
                    color: row.modelData.done ? Look.text3 : Look.text
                    font.strikeout: row.modelData.done
                    elide: Text.ElideRight; maximumLineCount: 1
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    visible: row.modelData.timed
                    text: row.modelData.time || ""
                    font.pixelSize: Look.fs(12); font.weight: Font.DemiBold; font.features: Look.tnum
                    color: Look.orange
                }
                IconButton {
                    size: 22; iconSize: 11
                    icon: "window-close-symbolic"
                    iconColor: Look.text3
                    onClicked: row.modelData.timed ? page.timer.removeReminder(row.modelData.index)
                                                   : page.todo.remove(row.modelData.index)
                }
            }
            Rectangle {   // hairline under each row
                anchors.left: parent.left; anchors.leftMargin: 30
                anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1
                color: Look.hairline
            }
        }
    }

    Text {
        anchors.centerIn: list
        visible: list.count === 0
        text: "Nothing to remember"
        font.pixelSize: Look.fs(14); font.weight: Font.Medium
        color: Look.text2
    }
}
