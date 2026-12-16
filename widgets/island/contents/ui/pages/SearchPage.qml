import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import "../parts"
import "../theme"

// SearchPage: Plasma's search (KRunner) in the island: apps, files, open windows, settings,
// a calculator ("=12*7" or just "12*7"), unit conversion, web shortcuts and the rest of your KRunner plugins.
// Type, then Enter for the top result; Up/Down to pick another; Esc clears, then closes.
Item {
    id: page
    signal done()

    Milou.ResultsModel {
        id: results
        limit: 30
        queryString: field.text
    }

    function runRow(i) {
        if (i < 0 || i >= list.count) return
        if (results.run(results.index(i, 0))) page.done()
    }

    Component.onCompleted: Qt.callLater(function () { field.forceActiveFocus() })

    Rectangle {
        id: box
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 38; radius: 19
        color: Look.surface1
        border.width: Look.panes ? 1 : 0
        border.color: Look.paneEdge
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14; anchors.rightMargin: 10
            spacing: 8
            Kirigami.Icon {
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                source: "search-symbolic"; isMask: true; color: Look.text2
            }
            QQC2.TextField {
                id: field
                Layout.fillWidth: true
                placeholderText: "Search apps, files, windows, or type a sum"
                placeholderTextColor: Look.text3
                color: Look.text
                font.pixelSize: Look.fs(14)
                background: null
                leftPadding: 0; rightPadding: 0
                onTextChanged: list.currentIndex = 0
                Keys.onReturnPressed: page.runRow(Math.max(0, list.currentIndex))
                Keys.onEnterPressed: page.runRow(Math.max(0, list.currentIndex))
                Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1)
                Keys.onEscapePressed: function (e) {
                    if (text.length) text = ""
                    else e.accepted = false            // empty: let the island close
                }
            }
            QQC2.BusyIndicator {
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                visible: results.querying
                running: visible
            }
        }
    }

    ListView {
        id: list
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: box.bottom; anchors.topMargin: 8; anchors.bottom: parent.bottom
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        model: results
        currentIndex: 0
        highlightMoveDuration: 0
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        section.property: "category"
        section.delegate: Text {
            required property string section
            width: ListView.view.width
            topPadding: 6; bottomPadding: 2; leftPadding: 4
            text: section
            color: Look.text3
            font.pixelSize: Look.fs(10); font.weight: Font.DemiBold
        }

        delegate: Rectangle {
            id: row
            required property var model
            required property int index
            readonly property bool current: ListView.isCurrentItem
            width: ListView.view.width
            height: 38
            radius: Look.radiusTile
            color: current ? Look.surface2 : rowArea.containsMouse ? Look.hover : "transparent"

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.runRow(row.index)
                onEntered: list.currentIndex = row.index
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 10
                spacing: 10
                Kirigami.Icon {
                    Layout.preferredWidth: 24; Layout.preferredHeight: 24
                    source: row.model.decoration || "application-x-executable"
                }
                Text {
                    Layout.fillWidth: true
                    text: row.model.display || ""
                    color: Look.text
                    font.pixelSize: Look.fs(13); font.weight: row.current ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Text {
                    Layout.maximumWidth: row.width * 0.45
                    text: row.model.subtext || ""
                    color: Look.text2
                    font.pixelSize: Look.fs(11)
                    elide: Text.ElideRight
                }
                Kirigami.Icon {
                    visible: row.current
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    source: "keyboard-enter-symbolic"; isMask: true; color: Look.text3
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: list.count === 0 && !results.querying
            text: field.text.length ? "No results" : "Meta+Space opens this from anywhere"
            color: Look.text3
            font.pixelSize: Look.fs(12)
        }
    }
}
