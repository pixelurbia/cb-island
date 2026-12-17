import QtQuick
import QtQuick.Layouts
import "../adapters"
import "../parts"
import "../theme"

// SystemDetail: what's behind one of the System tab's cards (CPU, memory, GPU or network), with the apps
// using it most. Asks island-helper.py `sysinfo KIND` every 2.5 s while it's open.
Item {
    id: det
    required property string kind        // cpu | ram | gpu | net
    required property string title
    signal back()

    property var info: null
    property string error: ""

    Helper { id: helper }
    function poll() {
        helper.run(["sysinfo", det.kind], function (r) {
            if (!r || r.error) { det.error = r ? r.error : "no answer"; return }
            det.error = ""; det.info = r
        })
    }
    Component.onCompleted: poll()
    Timer { interval: 2500; running: det.visible; repeat: true; onTriggered: det.poll() }

    function tint(p) { return p >= 90 ? Look.red : p >= 75 ? Look.orange : Look.text }
    function bytes(b) {
        if (b === null || b === undefined) return "—"
        if (b >= 1073741824) return (b / 1073741824).toFixed(1) + " GB"
        if (b >= 1048576) return Math.round(b / 1048576) + " MB"
        return Math.round(b / 1024) + " KB"
    }
    function rate(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : Math.round(b / 1024) + " KB/s" }

    // One list of apps: name (× how many processes), a bar and the value.
    component AppList: ColumnLayout {
        id: list
        property string heading: ""
        property string note: ""
        property var rows: []
        property var fmt: function (v) { return v }
        property real maxValue: 0             // 0 = the largest row is a full bar
        property bool pctTint: false
        Layout.fillWidth: true
        spacing: 3
        visible: heading.length > 0
        Text {
            text: list.heading
            font.pixelSize: Look.fs(11); font.weight: Font.DemiBold
            color: Look.text2
            Layout.topMargin: 4
        }
        Text {
            visible: list.rows.length === 0
            text: "Nothing right now"
            font.pixelSize: Look.fs(11); color: Look.text3
        }
        Repeater {
            model: list.rows
            RowLayout {
                id: r
                required property var modelData
                readonly property real peak: list.maxValue > 0 ? list.maxValue : (list.rows.length ? list.rows[0].value : 1)
                Layout.fillWidth: true
                spacing: 8
                Text {
                    Layout.preferredWidth: 120
                    text: r.modelData.name + (r.modelData.count > 1 ? "  ×" + r.modelData.count : "")
                    elide: Text.ElideRight
                    font.pixelSize: Look.fs(12); color: Look.text
                }
                LevelBar {
                    Layout.fillWidth: true
                    thickness: 4
                    value: r.peak > 0 ? Math.min(1, r.modelData.value / r.peak) : 0
                    fill: list.pctTint ? det.tint(r.modelData.value) : Look.text
                }
                Text {
                    Layout.preferredWidth: 64
                    horizontalAlignment: Text.AlignRight
                    text: list.fmt(r.modelData.value)
                    font.pixelSize: Look.fs(11); font.features: Look.tnum
                    color: Look.text2
                }
            }
        }
        Text {
            visible: list.note.length > 0
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: list.note
            font.pixelSize: Look.fs(10); color: Look.text3
        }
    }

    // A label and value on one line.
    component Fact: RowLayout {
        id: fact
        property string label: ""
        property string value: ""
        visible: value.length > 0
        Layout.fillWidth: true
        Text { text: fact.label; font.pixelSize: Look.fs(11); color: Look.text2; Layout.preferredWidth: 96 }
        Text {
            Layout.fillWidth: true
            text: fact.value; elide: Text.ElideRight
            font.pixelSize: Look.fs(12); font.features: Look.tnum; color: Look.text
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            IconButton { icon: "go-previous-symbolic"; size: 26; tip: "Back"; onClicked: det.back() }
            Text {
                text: det.title
                font.pixelSize: Look.fs(14); font.weight: Font.DemiBold
                color: Look.text
            }
            Item { Layout.fillWidth: true }
            Text {
                text: det.error.length ? "✗ " + det.error : det.info ? "" : "Looking…"
                elide: Text.ElideRight
                Layout.maximumWidth: 300
                font.pixelSize: Look.fs(11); color: Look.text3
            }
        }

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: body
                width: flick.width
                spacing: 6
                readonly property var i: det.info || ({})
                readonly property real leftW: Math.round(width * 0.44)

                // ---------------- CPU: facts and cores | apps
                RowLayout {
                    visible: det.kind === "cpu"
                    Layout.fillWidth: true
                    spacing: 18
                    ColumnLayout {
                        Layout.preferredWidth: body.leftW
                        Layout.maximumWidth: body.leftW; Layout.minimumWidth: body.leftW
                        Layout.alignment: Qt.AlignTop
                        spacing: 3
                        Fact { label: "Processor"; value: (body.i.model || "").replace(/ Processor$/, "") }
                        Fact {
                            label: "Now"
                            value: body.i.total !== undefined
                                   ? Math.round(body.i.total) + "%" + (body.i.mhz ? "  ·  " + (body.i.mhz / 1000).toFixed(2) + " GHz" : "")
                                     + (body.i.temp !== null && body.i.temp !== undefined ? "  ·  " + body.i.temp + " °C" : "")
                                   : ""
                        }
                        Fact { label: "Load"; value: body.i.load ? body.i.load.join("  ") + "  (1, 5, 15 min)" : "" }
                        Fact { label: "Processes"; value: body.i.procs ? String(body.i.procs) : "" }
                        Text {
                            visible: (body.i.cores || []).length > 0
                            text: "Cores"
                            font.pixelSize: Look.fs(11); font.weight: Font.DemiBold; color: Look.text2
                            Layout.topMargin: 4
                        }
                        // One bar per core.
                        Row {
                            id: coreRow
                            Layout.fillWidth: true
                            height: 30
                            spacing: 3
                            readonly property int n: Math.max(1, (body.i.cores || []).length)
                            Repeater {
                                model: body.i.cores || []
                                Rectangle {
                                    required property var modelData
                                    width: (coreRow.width - coreRow.spacing * (coreRow.n - 1)) / coreRow.n
                                    height: coreRow.height
                                    radius: 3
                                    color: Look.track
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: Math.max(2, parent.height * Math.min(100, parent.modelData) / 100)
                                        radius: 3
                                        color: det.tint(parent.modelData)
                                        Behavior on height { NumberAnimation { duration: 300 } }
                                    }
                                }
                            }
                        }
                    }
                    AppList {
                        Layout.alignment: Qt.AlignTop
                        heading: det.kind === "cpu" ? "Using the processor" : ""
                        rows: body.i.top || []
                        maxValue: 100 / Math.max(1, (body.i.cores || []).length) * 2
                        fmt: function (v) { return v.toFixed(1) + "%" }
                        note: "Share of the whole processor; an app's processes are added together."
                    }
                }

                // ---------------- Memory: facts | apps
                RowLayout {
                    visible: det.kind === "ram"
                    Layout.fillWidth: true
                    spacing: 18
                    ColumnLayout {
                        Layout.preferredWidth: body.leftW
                        Layout.maximumWidth: body.leftW; Layout.minimumWidth: body.leftW
                        Layout.alignment: Qt.AlignTop
                        spacing: 3
                        Fact { label: "In use"; value: body.i.total ? det.bytes(body.i.used) + " of " + det.bytes(body.i.total) + "  (" + Math.round(100 * body.i.used / body.i.total) + "%)" : "" }
                        LevelBar {
                            Layout.fillWidth: true
                            thickness: 6
                            value: body.i.total ? body.i.used / body.i.total : 0
                            fill: det.tint(body.i.total ? 100 * body.i.used / body.i.total : 0)
                        }
                        Fact { label: "Cache"; value: body.i.total ? det.bytes(body.i.cache) + "  (reusable)" : "" }
                        Fact { label: "Available"; value: body.i.total ? det.bytes(body.i.available) : "" }
                        Fact {
                            label: body.i.zram ? "Swap (zram)" : "Swap"
                            value: body.i.swapTotal ? det.bytes(body.i.swapUsed) + " of " + det.bytes(body.i.swapTotal) : (body.i.total ? "none" : "")
                        }
                    }
                    AppList {
                        Layout.alignment: Qt.AlignTop
                        heading: det.kind === "ram" ? "Using the most memory" : ""
                        rows: body.i.top || []
                        fmt: det.bytes
                        note: "Approximate: memory that apps share is counted for each of them."
                    }
                }

                // ---------------- GPU: one row per card, facts | apps now, video memory by app
                Repeater {
                    model: det.kind === "gpu" ? (body.i.cards || []) : []
                    RowLayout {
                        id: gcard
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.topMargin: index ? 10 : 0
                        spacing: 18
                        ColumnLayout {
                            Layout.preferredWidth: body.leftW
                            Layout.maximumWidth: body.leftW; Layout.minimumWidth: body.leftW
                            Layout.alignment: Qt.AlignTop
                            spacing: 3
                            Text {
                                text: gcard.modelData.name
                                font.pixelSize: Look.fs(12); font.weight: Font.DemiBold; color: Look.text
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            Fact {
                                label: "Now"
                                value: (gcard.modelData.busy !== null ? Math.round(gcard.modelData.busy) + "% busy" : "")
                                       + (gcard.modelData.temp !== null && gcard.modelData.temp !== undefined ? "  ·  " + gcard.modelData.temp + " °C" : "")
                                       + (gcard.modelData.watts ? "  ·  " + gcard.modelData.watts + " W" : "")
                            }
                            LevelBar {
                                Layout.fillWidth: true
                                thickness: 6
                                value: (gcard.modelData.busy || 0) / 100
                                fill: det.tint(gcard.modelData.busy || 0)
                            }
                            Fact {
                                label: "Video memory"
                                value: gcard.modelData.vramTotal ? det.bytes(gcard.modelData.vramUsed) + " of " + det.bytes(gcard.modelData.vramTotal) : ""
                            }
                            LevelBar {
                                visible: gcard.modelData.vramTotal > 0
                                Layout.fillWidth: true
                                thickness: 6
                                value: gcard.modelData.vramTotal ? gcard.modelData.vramUsed / gcard.modelData.vramTotal : 0
                                fill: det.tint(gcard.modelData.vramTotal ? 100 * gcard.modelData.vramUsed / gcard.modelData.vramTotal : 0)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: 4
                            AppList {
                                heading: "Using it now"
                                rows: gcard.modelData.top || []
                                maxValue: 100
                                pctTint: true
                                fmt: function (v) { return v.toFixed(1) + "%" }
                            }
                            AppList {
                                heading: "Video memory by app"
                                rows: gcard.modelData.vramTop || []
                                fmt: det.bytes
                            }
                        }
                    }
                }
                Text {
                    visible: det.kind === "gpu" && det.info !== null && (body.i.cards || []).length === 0
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                    text: "No graphics card reports its usage (AMD and Intel do through the kernel; NVIDIA needs nvidia-smi)."
                    font.pixelSize: Look.fs(11); color: Look.text3
                }

                // ---------------- Network: connections | apps
                RowLayout {
                    visible: det.kind === "net"
                    Layout.fillWidth: true
                    spacing: 18
                    ColumnLayout {
                        Layout.preferredWidth: body.leftW
                        Layout.maximumWidth: body.leftW; Layout.minimumWidth: body.leftW
                        Layout.alignment: Qt.AlignTop
                        spacing: 8
                        Repeater {
                            model: det.kind === "net" ? (body.i.ifaces || []) : []
                            ColumnLayout {
                                id: nic
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: nic.modelData.name + "  ·  " + (nic.modelData.kind === "wifi" ? "Wi-Fi" : nic.modelData.kind === "wired" ? "Wired" : "Virtual")
                                    font.pixelSize: Look.fs(12); font.weight: Font.DemiBold; color: Look.text
                                }
                                Fact { label: "Now"; value: "↓ " + det.rate(nic.modelData.down) + "   ↑ " + det.rate(nic.modelData.up) }
                                Fact { label: "Address"; value: (nic.modelData.addrs || []).join(", ") }
                                Fact { label: "Since start-up"; value: "↓ " + det.bytes(nic.modelData.rxTotal) + "   ↑ " + det.bytes(nic.modelData.txTotal) }
                            }
                        }
                        Text {
                            visible: det.info !== null && (body.i.ifaces || []).length === 0
                            text: "Not connected"
                            font.pixelSize: Look.fs(12); color: Look.text3
                        }
                    }
                    AppList {
                        Layout.alignment: Qt.AlignTop
                        heading: det.kind === "net" ? "Apps with internet connections open" : ""
                        rows: body.i.apps || []
                        fmt: function (v) { return v + (v === 1 ? " link" : " links") }
                        note: "Linux only tells admins how much each app downloads, so this counts open connections."
                    }
                }
            }
        }
    }
}
