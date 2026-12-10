import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "../parts"
import "../theme"

// TerminalPage: open new Konsole tabs: a shell or Claude Code, in your home folder or a saved project folder.
// Folders are set in Settings → Connections ("Terminal folders"), one per line.
Item {
    id: page
    required property var assistant
    property string status: ""

    readonly property var folders: {
        var list = [{ name: "Home", path: "" }]
        var lines = String(Plasmoid.configuration.terminalFolders || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
            var p = lines[i].trim()
            if (!p.length) continue
            var parts = p.replace(/\/+$/, "").split("/")
            list.push({ name: parts[parts.length - 1] || p, path: p })
        }
        return list
    }

    function open(run, path, name) {
        status = ""
        assistant.terminal(run, path, function (r) {
            page.status = !r ? "No answer from the helper"
                        : r.error ? r.error
                        : (run === "claude" ? "Claude Code opened in " : "Shell opened in ") + name
        })
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: page.folders
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width
                height: 44
                radius: 12
                color: Look.surface1
                border.width: Look.glass ? 1 : 0
                border.color: Look.paneEdge
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 8
                    spacing: 8
                    Kirigami.Icon {
                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                        source: row.modelData.path.length ? "folder-symbolic" : "user-home-symbolic"
                        isMask: true
                        color: Look.text2
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            elide: Text.ElideRight
                            font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Look.text
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: row.modelData.path.length > 0
                            text: row.modelData.path
                            elide: Text.ElideMiddle
                            font.pixelSize: 10
                            color: Look.text3
                        }
                    }
                    PillButton {
                        text: "Shell"
                        icon: "utilities-terminal-symbolic"
                        pillHeight: 28; pixelSize: 12
                        onClicked: page.open("shell", row.modelData.path, row.modelData.name)
                    }
                    PillButton {
                        text: "Claude"
                        icon: "dialog-messages-symbolic"
                        primary: true
                        accent: Look.purple
                        pillHeight: 28; pixelSize: 12
                        onClicked: page.open("claude", row.modelData.path, row.modelData.name)
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: page.status.length ? page.status : "Add project folders in the widget's settings → Connections"
            elide: Text.ElideRight
            font.pixelSize: 11
            color: page.status.length ? Look.text2 : Look.text3
        }
    }
}
