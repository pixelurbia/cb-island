import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../parts"
import "../theme"

// SystemPage: CPU (with a short history), memory, GPU and network as four cards. Click a card for its
// details and the apps using it most (SystemDetail). Sensors only run while this page is open.
Item {
    id: page
    required property var stats

    Component.onCompleted: stats.active = true
    Component.onDestruction: stats.active = false

    function tint(p) { return p >= 90 ? Look.red : p >= 75 ? Look.orange : Look.text }

    property string detail: ""          // "" = the four cards; cpu | ram | gpu | net = that card's details
    property string detailTitle: ""

    Loader {
        anchors.fill: parent
        active: page.detail.length > 0
        sourceComponent: SystemDetail {
            kind: page.detail
            title: page.detailTitle
            onBack: page.detail = ""
        }
    }

    GridLayout {
        visible: page.detail.length === 0
        anchors.fill: parent
        columns: 2
        rowSpacing: 8; columnSpacing: 8

        Repeater {
            model: [
                { key: "cpu", label: "CPU", icon: "cpu-symbolic" },
                { key: "ram", label: "Memory", icon: "memory-symbolic" },
                { key: "gpu", label: "GPU", icon: "video-display-symbolic" },
                { key: "net", label: "Network", icon: "network-wired-symbolic" }
            ]
            Rectangle {
                id: card
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Look.radiusCard
                color: cardArea.containsMouse ? Qt.tint(Look.surface1, Look.hover) : Look.surface1
                border.width: Look.panes ? 1 : 0
                border.color: Look.paneEdge
                scale: cardArea.pressed ? 0.985 : 1
                Behavior on color { ColorAnimation { duration: Look.quick } }
                Behavior on scale { NumberAnimation { duration: Look.quick } }

                MouseArea {
                    id: cardArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { page.detailTitle = card.modelData.label; page.detail = card.modelData.key }
                }

                readonly property real pct: modelData.key === "cpu" ? page.stats.cpu
                                          : modelData.key === "ram" ? page.stats.ram
                                          : modelData.key === "gpu" ? page.stats.gpu : -1
                readonly property string big: modelData.key === "net" ? "↓ " + page.stats.rate(page.stats.downKiBs)
                                            : modelData.key === "gpu" && !page.stats.hasGpu ? "—"
                                            : Math.round(pct) + "%"
                readonly property string small: modelData.key === "ram" ? ""
                                              : modelData.key === "net" ? "↑ " + page.stats.rate(page.stats.upKiBs)
                                              : modelData.key === "gpu" && !page.stats.hasGpu ? "not reported" : ""

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: card.modelData.label
                            font.pixelSize: Look.fs(12); font.weight: Font.DemiBold
                            color: Look.text2
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: card.small
                            font.pixelSize: Look.fs(11); font.weight: Font.Medium; font.features: Look.tnum
                            color: Look.text3
                        }
                        Text {
                            text: "›"
                            font.pixelSize: Look.fs(14)
                            color: cardArea.containsMouse ? Look.text2 : Look.text3
                        }
                    }
                    // Memory: physical RAM and swap, one row each.
                    Repeater {
                        model: card.modelData.key === "ram"
                               ? [{ name: "RAM", pct: page.stats.ram, used: page.stats.ramUsedGiB, total: page.stats.ramTotalGiB, show: true },
                                  { name: "Swap", pct: page.stats.swap, used: page.stats.swapUsedGiB, total: page.stats.swapTotalGiB, show: page.stats.hasSwap }]
                               : []
                        RowLayout {
                            id: memRow
                            required property var modelData
                            visible: modelData.show
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.preferredWidth: 34
                                text: memRow.modelData.name
                                font.pixelSize: Look.fs(11); font.weight: Font.Medium
                                color: Look.text2
                            }
                            Text {
                                Layout.preferredWidth: 34
                                text: Math.round(memRow.modelData.pct) + "%"
                                font.pixelSize: Look.fs(14); font.weight: Font.Normal; font.features: Look.tnum
                                color: page.tint(memRow.modelData.pct)
                            }
                            LevelBar {
                                Layout.fillWidth: true
                                thickness: 4
                                value: Math.min(1, memRow.modelData.pct / 100)
                                fill: page.tint(memRow.modelData.pct)
                            }
                            Text {
                                text: memRow.modelData.used + " / " + memRow.modelData.total + " GB"
                                font.pixelSize: Look.fs(10); font.features: Look.tnum
                                color: Look.text3
                            }
                        }
                    }
                    Text {
                        visible: card.modelData.key === "ram" && !page.stats.hasSwap
                        text: "No swap"
                        font.pixelSize: Look.fs(10); color: Look.text3
                    }

                    RowLayout {
                        visible: card.modelData.key !== "ram"
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            text: card.big
                            font.pixelSize: Look.fs(18); font.weight: Font.Normal; font.features: Look.tnum
                            color: card.pct >= 0 ? page.tint(card.pct) : Look.text
                        }
                        // CPU gets a sparkline; the others a level bar.
                        Canvas {
                            id: spark
                            visible: card.modelData.key === "cpu"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            property var data: page.stats.cpuHistory
                            onDataChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.reset()
                                var d = data || []
                                if (d.length < 2) return
                                ctx.strokeStyle = Look.text; ctx.lineWidth = 1.5; ctx.lineJoin = "round"
                                ctx.beginPath()
                                for (var i = 0; i < d.length; i++) {
                                    var x = width * i / 29, y = height - 1 - (height - 2) * Math.min(100, d[i]) / 100
                                    i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)
                                }
                                ctx.stroke()
                            }
                        }
                        LevelBar {
                            visible: card.modelData.key === "ram" || (card.modelData.key === "gpu" && page.stats.hasGpu)
                            Layout.fillWidth: true
                            value: card.pct / 100
                            fill: page.tint(card.pct)
                        }
                        Item { visible: card.modelData.key === "net" || (card.modelData.key === "gpu" && !page.stats.hasGpu); Layout.fillWidth: true }
                    }
                }
            }
        }
    }
}
