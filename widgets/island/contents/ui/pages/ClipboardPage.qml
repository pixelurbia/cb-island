import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.private.clipboard as Clip
import "../parts"
import "../theme"

// ClipboardPage: Plasma's clipboard history (Klipper) in the island. Click an entry to copy it again,
// star entries to keep them, drag one out into another app. Text, images and files.
Item {
    id: page

    Clip.HistoryModel { id: history }

    readonly property int typeText: 2
    readonly property int typeImage: 4
    readonly property int typeFiles: 8
    property string copiedUuid: ""
    property bool confirmClear: false

    function escapeRe(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") }
    function fileName(u) { var s = decodeURIComponent(String(u)); return s.substring(s.lastIndexOf("/") + 1) }

    Timer { id: copiedTimer; interval: 1200; onTriggered: page.copiedUuid = "" }
    Timer { id: clearTimer; interval: 3000; onTriggered: page.confirmClear = false }

    // ---- search, all/starred, clear ----
    RowLayout {
        id: head
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        spacing: 6

        Rectangle {
            Layout.fillWidth: true
            height: 30; radius: 15
            color: Look.surface1
            border.width: Look.glass ? 1 : 0
            border.color: Look.paneEdge
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 11; anchors.rightMargin: 6
                spacing: 6
                Kirigami.Icon {
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    source: "search-symbolic"; isMask: true; color: Look.text2
                }
                QQC2.TextField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: "Search clipboard history"
                    placeholderTextColor: Look.text3
                    color: Look.text
                    font.pixelSize: Look.fs(12)
                    background: null
                    leftPadding: 0; rightPadding: 0
                    Keys.onEscapePressed: text = ""
                }
            }
        }
        Repeater {
            model: [{ label: "All", starred: false }, { label: "Starred", starred: true }]
            delegate: Rectangle {
                required property var modelData
                readonly property bool current: history.starredOnly === modelData.starred
                height: 30; radius: 15
                width: chipLabel.implicitWidth + 22
                color: current ? Look.dark : chipArea.containsMouse ? Look.surface2 : Look.surface1
                Text {
                    id: chipLabel
                    anchors.centerIn: parent
                    text: modelData.label
                    color: current ? Look.inverse : Look.text
                    font.pixelSize: Look.fs(11); font.weight: Font.Medium
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: history.starredOnly = modelData.starred
                }
            }
        }
        IconButton {
            size: 30
            icon: "edit-clear-history-symbolic"
            filled: page.confirmClear
            fillColor: Look.red
            tip: page.confirmClear ? "Click again to clear the clipboard history" : "Clear history"
            onClicked: {
                if (!page.confirmClear) { page.confirmClear = true; clearTimer.restart(); return }
                page.confirmClear = false
                history.clearHistory()
            }
        }
    }

    // ---- history ----
    ListView {
        id: list
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: head.bottom; anchors.topMargin: 8; anchors.bottom: parent.bottom
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        model: KItemModels.KSortFilterProxyModel {
            sourceModel: history
            filterRoleName: "display"
            filterRegularExpression: RegExp(page.escapeRe(search.text), "i")
        }

        delegate: Rectangle {
            id: row
            required property var model
            required property int index
            readonly property int kind: Number(model.type)
            readonly property var files: kind === page.typeFiles ? String(model.display || "").split(" ") : []
            readonly property bool copied: page.copiedUuid === model.uuid
            width: ListView.view.width
            height: kind === page.typeImage ? 64 : 38
            radius: Look.radiusTile
            color: rowArea.pressed ? Look.surface3 : rowArea.containsMouse ? Look.surface2 : Look.surface1

            // Drag an entry out into another app.
            Drag.active: dragger.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: kind === page.typeFiles ? { "text/uri-list": files }
                         : kind === page.typeText ? { "text/plain": String(model.display || "") } : {}
            DragHandler { id: dragger; enabled: row.kind !== page.typeImage; target: null }

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    history.moveToTop(row.model.uuid)      // puts it back on the clipboard
                    page.copiedUuid = row.model.uuid
                    copiedTimer.restart()
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 4
                spacing: 8

                // text
                Text {
                    visible: row.kind === page.typeText
                    Layout.fillWidth: true
                    text: String(row.model.display || "").substring(0, 300).replace(/\s+/g, " ").trim()
                    color: Look.text
                    font.pixelSize: Look.fs(12)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
                // image
                Image {
                    visible: row.kind === page.typeImage
                    Layout.preferredHeight: 54
                    Layout.preferredWidth: row.kind === page.typeImage && row.model.imageSize.height > 0
                        ? Math.min(240, Math.round(54 * row.model.imageSize.width / row.model.imageSize.height)) : 0
                    source: row.kind === page.typeImage ? row.model.decoration : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.height: 108
                }
                Text {
                    visible: row.kind === page.typeImage
                    Layout.fillWidth: true
                    text: row.kind === page.typeImage ? row.model.imageSize.width + " × " + row.model.imageSize.height : ""
                    color: Look.text2
                    font.pixelSize: Look.fs(10); font.features: Look.tnum
                }
                // files
                Kirigami.Icon {
                    visible: row.kind === page.typeFiles
                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                    source: "document-multiple-symbolic"; isMask: true; color: Look.text2
                }
                Text {
                    visible: row.kind === page.typeFiles
                    Layout.fillWidth: true
                    text: row.files.length === 1 ? page.fileName(row.files[0])
                        : row.files.length > 1 ? row.files.length + " files: " + row.files.slice(0, 3).map(page.fileName).join(", ") : ""
                    color: Look.text
                    font.pixelSize: Look.fs(12)
                    elide: Text.ElideRight
                }

                Text {
                    visible: row.copied
                    text: "Copied"
                    color: Look.green
                    font.pixelSize: Look.fs(10); font.weight: Font.DemiBold
                }
                IconButton {
                    size: 26
                    visible: rowArea.containsMouse || hovered || row.model.starred
                    icon: row.model.starred ? "starred-symbolic" : "non-starred-symbolic"
                    iconColor: row.model.starred ? Look.orange : Look.text2
                    tip: row.model.starred ? "Unstar" : "Star"
                    onClicked: row.model.starred = !row.model.starred
                }
                IconButton {
                    size: 26
                    visible: rowArea.containsMouse || hovered
                    icon: "edit-delete-symbolic"
                    iconColor: Look.text2
                    tip: "Remove"
                    onClicked: history.remove(row.model.uuid)
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: search.text.length ? "Nothing matches"
                : history.starredOnly ? "No starred entries yet"
                : "Nothing copied yet"
            color: Look.text3
            font.pixelSize: Look.fs(12)
        }
    }
}
