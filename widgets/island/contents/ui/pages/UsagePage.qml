import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../parts"
import "../theme"

// UsagePage: AI agent usage from local logs. Claude Code: the current 5-hour window and the
// last 7 days (bars against your own budget if you set one in Settings → Connections).
// OpenCode: messages and tokens this week.
Item {
    id: page
    required property var usage

    Component.onCompleted: usage.active = true
    Component.onDestruction: usage.active = false

    readonly property var c: usage.claude
    readonly property var o: usage.opencode
    readonly property bool showClaude: c !== null && c.available && Plasmoid.configuration.usageClaude
    readonly property bool showOpen: o !== null && o.available && Plasmoid.configuration.usageOpenCode
    readonly property bool showLocal: Plasmoid.configuration.usageLocal && usage.servers.length > 0
    readonly property var liveServers: usage.servers.filter(function (x) { return x.state === "running" || x.state === "locked" })

    function until(iso) {
        if (!iso) return ""
        var ms = new Date(iso).getTime() - Date.now()
        if (ms <= 0) return "now"
        var h = Math.floor(ms / 3600000), m = Math.floor((ms % 3600000) / 60000)
        return (h > 0 ? h + "h " : "") + m + "m"
    }
    function barColor(p) { return p >= 0.95 ? Look.red : p >= 0.8 ? Look.orange : Look.purple }

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // ---------------- Claude Code ----------------
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 3
            radius: Look.radiusCard
            color: Look.surface1
            border.width: Look.glass ? 1 : 0
            border.color: Look.paneEdge
            visible: page.showClaude

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Rectangle { width: 8; height: 8; radius: 4; color: "#d97757" }   // Claude's clay
                    Text { text: "Claude Code"; font.pixelSize: Look.fs(13); font.weight: Font.DemiBold; color: Look.text }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: page.c ? page.c.lastModel.replace(/^claude-/, "") : ""
                        font.pixelSize: Look.fs(11); color: Look.text3
                    }
                }

                // 5-hour window
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "5-hour"; font.pixelSize: Look.fs(12); font.weight: Font.Medium; color: Look.text2; Layout.preferredWidth: 50 }
                    Text {
                        text: page.c && page.c.blockActive ? page.usage.short(page.c.blockTokens) + (page.usage.blockBudget > 0 ? " / " + page.usage.short(page.usage.blockBudget) : "") : "idle"
                        font.pixelSize: Look.fs(15); font.weight: Font.Normal; font.features: Look.tnum
                        color: page.usage.blockPct >= 0.8 ? page.barColor(page.usage.blockPct) : Look.text
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: page.c && page.c.blockActive
                        text: "resets in " + page.until(page.c ? page.c.blockResetsAt : "")
                        font.pixelSize: Look.fs(11); font.features: Look.tnum; color: Look.text3
                    }
                }
                LevelBar {
                    Layout.fillWidth: true
                    // With a budget: share of it. Without one: how far through the 5 hours we are.
                    value: page.usage.blockPct >= 0 ? Math.min(1, page.usage.blockPct)
                         : page.c && page.c.blockActive ? 1 - (new Date(page.c.blockResetsAt).getTime() - Date.now()) / 18000000 : 0
                    fill: page.usage.blockPct >= 0 ? page.barColor(page.usage.blockPct) : Look.text3
                }

                // Week: daily bars
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "7 days"; font.pixelSize: Look.fs(12); font.weight: Font.Medium; color: Look.text2; Layout.preferredWidth: 50 }
                    Text {
                        text: page.c ? page.usage.short(page.c.weekTokens) + (page.usage.weekBudget > 0 ? " / " + page.usage.short(page.usage.weekBudget) : "") : ""
                        font.pixelSize: Look.fs(15); font.weight: Font.Normal; font.features: Look.tnum
                        color: page.usage.weekPct >= 0.8 ? page.barColor(page.usage.weekPct) : Look.text
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: page.c ? page.c.weekRequests + " requests" : ""
                        font.pixelSize: Look.fs(11); font.features: Look.tnum; color: Look.text3
                    }
                }
                Row {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 4
                    readonly property var days: page.c ? page.c.daily : []
                    readonly property real peak: Math.max.apply(null, [1].concat(days))
                    Repeater {
                        model: parent.days
                        Item {
                            required property real modelData
                            required property int index
                            width: (parent.width - 6 * 4) / 7
                            height: parent.height
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(3, (parent.height) * parent.modelData / parent.parent.peak)
                                radius: 3
                                color: parent.index === 6 ? Look.purple : Qt.rgba(Look.purple.r, Look.purple.g, Look.purple.b, 0.35)
                            }
                        }
                    }
                }
            }
        }

        // ---------------- OpenCode + local LLM servers ----------------
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 2
            radius: Look.radiusCard
            color: Look.surface1
            border.width: Look.glass ? 1 : 0
            border.color: Look.paneEdge
            visible: page.showOpen || page.showLocal

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle { width: 8; height: 8; radius: 4; color: Look.teal }
                    Text { text: page.showOpen ? "OpenCode" : "Local AI"; font.pixelSize: Look.fs(13); font.weight: Font.DemiBold; color: Look.text }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: page.showOpen
                        text: page.o ? page.o.lastModel : ""
                        font.pixelSize: Look.fs(11); color: Look.text3
                        elide: Text.ElideLeft; Layout.maximumWidth: 110
                    }
                }
                Item { Layout.fillHeight: true }
                RowLayout {
                    visible: page.showOpen
                    spacing: 6
                    Text {
                        text: page.o ? page.o.todayMessages : "0"
                        font.pixelSize: Look.fs(26); font.weight: Font.Light; font.features: Look.tnum; font.letterSpacing: -0.5
                        color: Look.text
                    }
                    Text {
                        Layout.alignment: Qt.AlignBaseline
                        text: "replies today"; font.pixelSize: Look.fs(12); color: Look.text2
                    }
                }
                Text {
                    visible: page.showOpen
                    text: page.o ? page.o.weekMessages + " this week" + (page.o.weekTokens > 0 ? " · " + page.usage.short(page.o.weekTokens) + " tokens" : "") : ""
                    font.pixelSize: Look.fs(11); font.features: Look.tnum; color: Look.text3
                }
                Item { Layout.fillHeight: true; visible: page.showOpen && page.showLocal }

                // Local servers: green = running with a model loaded, orange = needs a token, grey = idle/offline.
                Repeater {
                    model: page.showLocal ? page.liveServers : []
                    RowLayout {
                        id: srv
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            width: 7; height: 7; radius: 3.5
                            color: srv.modelData.state === "locked" ? Look.orange
                                 : srv.modelData.models.length ? Look.green : Look.text3
                        }
                        Text {
                            Layout.fillWidth: true
                            text: srv.modelData.kind + " · " + (srv.modelData.state === "locked" ? "needs API token"
                                  : srv.modelData.models.length ? srv.modelData.models.join(", ") : "no model loaded")
                            font.pixelSize: Look.fs(11); color: Look.text2
                            elide: Text.ElideRight
                        }
                    }
                }
                Text {
                    visible: page.showLocal && page.liveServers.length === 0
                    text: "No local LLM server running"
                    font.pixelSize: Look.fs(11); color: Look.text3
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        width: parent.width - 40
        visible: page.c === null && page.o === null || (page.c !== null && !page.showClaude && !page.showOpen && !page.showLocal)
        text: page.usage.error.length ? "Couldn't read usage: " + page.usage.error
            : page.c === null ? "Reading usage…"
            : "No Claude Code or OpenCode logs found on this computer.\nIf they live somewhere else, set the folders in the widget's settings → Connections."
        font.pixelSize: Look.fs(13); color: Look.text2
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
    }
}
