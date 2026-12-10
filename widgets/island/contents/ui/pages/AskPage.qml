import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "../parts"
import "../theme"

// AskPage: prompt Claude (or another AI client) from the island.
// Enter sends, Shift+Enter adds a line. Answers are selectable and have a copy button.
Item {
    id: page
    required property var assistant
    property var island: null            // IslandShape, to pause its spring while the height is dragged
    property string openError: ""

    Component.onCompleted: Qt.callLater(function () { input.forceActiveFocus() })

    ColumnLayout {
        anchors.fill: parent
        anchors.bottomMargin: 10      // room for the drag handle
        spacing: 8

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: page.assistant.messages.length + (page.assistant.busy ? 1 : 0)
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            onCountChanged: Qt.callLater(function () { list.positionViewAtEnd() })

            delegate: Item {
                id: row
                required property int index
                readonly property bool thinking: index >= page.assistant.messages.length
                readonly property var msg: thinking ? { role: "assistant", content: "" } : page.assistant.messages[index]
                readonly property bool mine: msg.role === "user"
                width: list.width
                height: bubble.height

                Rectangle {
                    id: bubble
                    anchors.right: row.mine ? parent.right : undefined
                    anchors.left: row.mine ? undefined : parent.left
                    width: Math.min(row.width * (row.mine ? 0.8 : 1), body.naturalWidth + 24 + (copy.visible ? 26 : 0))
                    height: Math.max(30, body.contentHeight + 14)
                    radius: 14
                    color: row.mine ? Look.purple
                         : row.msg.role === "error" ? Qt.rgba(Look.red.r, Look.red.g, Look.red.b, 0.12)
                         : Look.surface1

                    TextEdit {
                        id: body
                        x: 12; y: 7
                        width: bubble.width - 24 - (copy.visible ? 26 : 0)
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        text: row.thinking ? "…" : row.msg.content
                        font.pixelSize: 13
                        color: row.mine ? Look.inverse : row.msg.role === "error" ? Look.red : Look.text
                        selectionColor: Qt.rgba(Look.purple.r, Look.purple.g, Look.purple.b, 0.3)
                        // Natural one-line width, so short answers get short bubbles.
                        readonly property real naturalWidth: Math.min(tm.advanceWidth + 2, row.width * (row.mine ? 0.8 : 1) - 24)
                        TextMetrics { id: tm; font: body.font; text: body.text }

                        SequentialAnimation on opacity {
                            running: row.thinking; loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: 500 }
                            NumberAnimation { to: 1; duration: 500 }
                        }
                    }
                    IconButton {
                        id: copy
                        visible: row.msg.role === "assistant" && !row.thinking
                        anchors.right: parent.right; anchors.rightMargin: 4
                        anchors.top: parent.top; anchors.topMargin: 3
                        size: 24; iconSize: 13
                        icon: "edit-copy-symbolic"
                        iconColor: Look.text3
                        onClicked: { body.selectAll(); body.copy(); body.deselect() }
                    }
                }
            }

            // Empty state.
            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: page.assistant.messages.length === 0 && !page.assistant.busy
                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 28; height: 28
                    source: "dialog-messages-symbolic"; isMask: true
                    color: Look.purple
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Ask " + page.assistant.label
                    font.pixelSize: 14; font.weight: Font.DemiBold
                    color: Look.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Change the AI client in the widget's settings → Connections"
                    font.pixelSize: 11
                    color: Look.text3
                }
            }
        }

        // Continue this conversation elsewhere (Claude Code keeps it as a real session).
        RowLayout {
            Layout.fillWidth: true
            visible: page.assistant.isClaude && page.assistant.sessionLive
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: page.openError.length ? page.openError : "Continue this chat in"
                elide: Text.ElideRight
                font.pixelSize: 11
                color: page.openError.length ? Look.red : Look.text3
            }
            PillButton {
                text: "Terminal"
                icon: "utilities-terminal-symbolic"
                pillHeight: 24; pixelSize: 11
                onClicked: page.openIn("terminal")
            }
            PillButton {
                text: "Claude app"
                icon: "window-new-symbolic"
                pillHeight: 24; pixelSize: 11
                onClicked: page.openIn("desktop")
            }
        }

        // Prompt line.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(72, Math.max(34, input.implicitHeight + 14))
                radius: 17
                color: Look.surface1
                border.width: input.activeFocus ? 1.5 : 0
                border.color: Qt.rgba(Look.purple.r, Look.purple.g, Look.purple.b, 0.6)
                QQC2.ScrollView {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 8
                    anchors.topMargin: 2; anchors.bottomMargin: 2
                    QQC2.TextArea {
                        id: input
                        background: null
                        placeholderText: page.assistant.busy ? "Waiting for " + page.assistant.label + "…" : "Ask " + page.assistant.label + "…"
                        wrapMode: TextEdit.Wrap
                        font.pixelSize: 13
                        color: Look.text
                        verticalAlignment: TextEdit.AlignVCenter
                        Keys.onReturnPressed: function (e) {
                            if (e.modifiers & Qt.ShiftModifier) { e.accepted = false; return }
                            page.submit()
                        }
                        Keys.onEnterPressed: page.submit()
                    }
                }
            }
            IconButton {
                icon: "go-up-symbolic"
                size: 34; iconSize: 16
                filled: true
                fillColor: Look.purple
                enabled: input.text.trim().length > 0 && !page.assistant.busy
                opacity: enabled ? 1 : 0.4
                onClicked: page.submit()
            }
            IconButton {
                icon: "edit-clear-all-symbolic"
                size: 30; iconSize: 15
                iconColor: Look.text2
                visible: page.assistant.messages.length > 0 || page.assistant.busy
                onClicked: page.assistant.clear()
            }
            // Open a plain shell (new Konsole tab) in the Ask working folder.
            IconButton {
                icon: "utilities-terminal-symbolic"
                size: 30; iconSize: 15
                iconColor: Look.text2
                onClicked: {
                    page.openError = ""
                    page.assistant.terminal("shell", Plasmoid.configuration.assistantFolder, function (r) {
                        if (r && r.error) page.openError = r.error
                    })
                }
            }
        }
    }

    // Drag handle: makes the Ask tab taller or shorter (remembered in the settings).
    Item {
        id: grip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 80; height: 12
        Rectangle {
            anchors.centerIn: parent
            width: 36; height: 4; radius: 2
            color: gripArea.containsMouse || gripArea.pressed ? Look.text2 : Look.text3
            opacity: gripArea.containsMouse || gripArea.pressed ? 0.9 : 0.45
        }
        MouseArea {
            id: gripArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            preventStealing: true
            property real startY: 0
            property int startH: 0
            onPressed: function (m) {
                startY = mapToGlobal(m.x, m.y).y
                startH = Plasmoid.configuration.askHeight
                if (page.island) page.island.instant = true
            }
            onPositionChanged: function (m) {
                if (!pressed) return
                var maxH = Math.max(300, (Screen.desktopAvailableHeight || 1000) - 140)
                var h = Math.round(startH + mapToGlobal(m.x, m.y).y - startY)
                Plasmoid.configuration.askHeight = Math.max(236, Math.min(maxH, h))
            }
            onReleased: if (page.island) page.island.instant = false
            onCanceled: if (page.island) page.island.instant = false
        }
    }

    function openIn(where) {
        openError = ""
        assistant.openIn(where, function (r) {
            if (r && r.error) page.openError = r.error
        })
    }

    function submit() {
        if (!input.text.trim().length || assistant.busy) return
        assistant.send(input.text)
        input.text = ""
    }
}
