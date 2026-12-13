import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "../parts"
import "../theme"

// ShelfPage: files you dropped on the pill or the island, kept until you remove them.
// Drag one out (or "Drag all") into another app or folder; click to open. The shelf only remembers
// where the files are: nothing is copied, so a file you move or delete elsewhere drops off the shelf's use.
Item {
    id: page

    readonly property var items: {
        try { var a = JSON.parse(Plasmoid.configuration.shelfItems || "[]"); return Array.isArray(a) ? a : [] }
        catch (e) { return [] }
    }
    function save(a) { Plasmoid.configuration.shelfItems = JSON.stringify(a) }
    function remove(u) { save(items.filter(function (x) { return x !== u })) }

    function fileName(u) {
        var s = decodeURIComponent(String(u)).replace(/\/+$/, "")
        return s.substring(s.lastIndexOf("/") + 1)
    }
    function ext(u) { var n = fileName(u); var i = n.lastIndexOf("."); return i > 0 ? n.substring(i + 1).toLowerCase() : "" }
    function isImage(u) { return ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif"].indexOf(ext(u)) >= 0 }
    function iconFor(u) {
        var e = ext(u)
        if (e === "") return "folder"
        if (["pdf"].indexOf(e) >= 0) return "application-pdf"
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(e) >= 0) return "application-x-archive"
        if (["mp3", "flac", "ogg", "wav", "m4a", "opus"].indexOf(e) >= 0) return "audio-x-generic"
        if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(e) >= 0) return "video-x-generic"
        if (["txt", "md", "log", "json", "xml", "csv"].indexOf(e) >= 0) return "text-x-generic"
        if (["doc", "docx", "odt"].indexOf(e) >= 0) return "x-office-document"
        if (["xls", "xlsx", "ods"].indexOf(e) >= 0) return "x-office-spreadsheet"
        if (["blend", "obj", "fbx", "glb", "gltf", "stl"].indexOf(e) >= 0) return "application-x-blender"
        return "text-x-generic"
    }

    // ---- empty: one big drop target hint ----
    Rectangle {
        anchors.fill: parent
        visible: page.items.length === 0
        radius: Look.radiusCard
        color: "transparent"
        border.width: 1
        border.color: Look.alpha(Look.text, 0.16)
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 6
            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 28; implicitHeight: 28
                source: "folder-download-symbolic"; isMask: true; color: Look.text2
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Drop files on the pill or here to keep them handy"
                color: Look.text2
                font.pixelSize: Look.fs(12)
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Then drag them out into any app or folder"
                color: Look.text3
                font.pixelSize: Look.fs(11)
            }
        }
    }

    // ---- header: count, drag all, clear ----
    RowLayout {
        id: head
        visible: page.items.length > 0
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        spacing: 6
        Text {
            Layout.fillWidth: true
            text: page.items.length === 1 ? "1 item" : page.items.length + " items"
            color: Look.text2
            font.pixelSize: Look.fs(11); font.weight: Font.DemiBold
        }
        Rectangle {
            id: dragAll
            height: 26; radius: 13
            width: dragAllRow.implicitWidth + 20
            color: dragAllHandler.active ? Look.surface3 : dragAllHover.hovered ? Look.surface2 : Look.surface1
            Drag.active: dragAllHandler.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            Drag.mimeData: { "text/uri-list": page.items }
            DragHandler { id: dragAllHandler; target: null }
            HoverHandler { id: dragAllHover; cursorShape: Qt.OpenHandCursor }
            RowLayout {
                id: dragAllRow
                anchors.centerIn: parent
                spacing: 5
                Kirigami.Icon { implicitWidth: 13; implicitHeight: 13; source: "transform-move"; isMask: true; color: Look.text }
                Text { text: "Drag all"; color: Look.text; font.pixelSize: Look.fs(11); font.weight: Font.Medium }
            }
        }
        IconButton {
            size: 26
            icon: "edit-clear-all-symbolic"
            iconColor: Look.text2
            tip: "Clear the shelf (the files themselves are not touched)"
            onClicked: page.save([])
        }
    }

    // ---- items ----
    GridView {
        id: grid
        visible: page.items.length > 0
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: head.bottom; anchors.topMargin: 8; anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        readonly property int cols: Math.max(1, Math.floor(width / 96))
        cellWidth: width / cols
        cellHeight: 92
        model: page.items

        delegate: Item {
            id: cell
            required property var modelData
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight

            Rectangle {
                id: tile
                anchors.fill: parent
                anchors.margins: 3
                radius: Look.radiusTile
                color: dragger.active ? Look.surface3 : hover.hovered ? Look.surface2 : "transparent"

                Drag.active: dragger.active
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
                Drag.mimeData: { "text/uri-list": [cell.modelData] }
                DragHandler { id: dragger; target: null }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !removeBtn.hovered; onTapped: Qt.openUrlExternally(cell.modelData) }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        Image {
                            anchors.centerIn: parent
                            visible: page.isImage(cell.modelData) && status === Image.Ready
                            width: 48; height: 48
                            source: page.isImage(cell.modelData) ? cell.modelData : ""
                            sourceSize: Qt.size(96, 96)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            visible: !page.isImage(cell.modelData)
                            implicitWidth: 40; implicitHeight: 40
                            source: page.iconFor(cell.modelData)
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.fileName(cell.modelData)
                        color: Look.text
                        font.pixelSize: Look.fs(10)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                    }
                }
                IconButton {
                    id: removeBtn
                    anchors.top: parent.top; anchors.right: parent.right
                    anchors.margins: 2
                    size: 20
                    visible: hover.hovered
                    icon: "window-close-symbolic"
                    iconColor: Look.text2
                    tip: "Remove from the shelf"
                    onClicked: page.remove(cell.modelData)
                }
            }
        }
    }
}
