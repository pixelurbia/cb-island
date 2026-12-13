import QtQuick
import QtQuick.Layouts
import "../parts"
import "../theme"

// CalendarPage: today on the left, a compact month grid on the right (today = red circle).
Item {
    id: page

    property var feed: null                 // CalendarFeed (Proton etc.), may be null
    readonly property bool hasFeed: feed !== null && feed.enabled_
    property date today: new Date()
    property date selected: new Date()
    Component.onCompleted: if (feed) feed.refreshIfStale()
    readonly property var dayEvents: { if (!hasFeed) return []; feed.events; return feed.eventsOn(selected) }
    function timeOf(d) { return Qt.formatTime(d, Qt.locale().timeFormat(Locale.ShortFormat)) }
    property int shownMonth: today.getMonth()
    property int shownYear: today.getFullYear()
    readonly property int firstDow: Qt.locale().firstDayOfWeek % 7   // 0 = Sunday

    Timer {
        interval: 60000; repeat: true; running: page.visible
        onTriggered: page.today = new Date()
    }

    function shift(delta) {
        var m = shownMonth + delta
        shownYear += Math.floor(m / 12)
        shownMonth = ((m % 12) + 12) % 12
    }
    function isoWeek(d) {
        var t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7))
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7)
    }
    function cells() {
        var first = new Date(shownYear, shownMonth, 1)
        var offset = (first.getDay() - firstDow + 7) % 7
        var days = new Date(shownYear, shownMonth + 1, 0).getDate()
        var rows = Math.ceil((offset + days) / 7)
        var out = []
        for (var i = 0; i < rows * 7; i++) {
            var d = new Date(shownYear, shownMonth, i - offset + 1)
            out.push({
                day: d.getDate(),
                inMonth: d.getMonth() === shownMonth,
                isToday: d.toDateString() === today.toDateString(),
                isSelected: d.toDateString() === selected.toDateString(),
                hasEvents: hasFeed && feed.hasEvents(d),
                date: d
            })
        }
        return out
    }

    RowLayout {
        anchors.fill: parent
        spacing: 18

        // ---------------- Month grid: compact, fixed width on the left ----------------
        ColumnLayout {
            Layout.preferredWidth: 196
            Layout.minimumWidth: 196
            Layout.maximumWidth: 196
            Layout.fillHeight: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: Qt.locale().standaloneMonthName(page.shownMonth) + (page.shownYear !== page.today.getFullYear() ? " " + page.shownYear : "")
                    font.pixelSize: Look.fs(12); font.weight: Font.DemiBold
                    color: Look.red
                    elide: Text.ElideRight
                    leftPadding: 2
                }
                IconButton { size: 20; iconSize: 11; icon: "go-previous-symbolic"; onClicked: page.shift(-1) }
                IconButton {
                    size: 20; iconSize: 11; icon: "go-home-symbolic"
                    visible: page.shownMonth !== page.today.getMonth() || page.shownYear !== page.today.getFullYear()
                    onClicked: { page.shownMonth = page.today.getMonth(); page.shownYear = page.today.getFullYear(); page.selected = page.today }
                }
                IconButton { size: 20; iconSize: 11; icon: "go-next-symbolic"; onClicked: page.shift(1) }
            }

            Grid {
                id: grid
                Layout.fillWidth: true
                Layout.topMargin: 2
                columns: 7
                rowSpacing: 0
                readonly property real cell: width / 7

                Repeater {
                    model: 7
                    Text {
                        required property int index
                        width: grid.cell; height: 15
                        horizontalAlignment: Text.AlignHCenter
                        text: Qt.locale().dayName((index + page.firstDow) % 7, Locale.NarrowFormat)
                        font.pixelSize: Look.fs(9); font.weight: Font.DemiBold
                        color: Look.text3
                    }
                }
                Repeater {
                    model: { page.shownMonth; page.shownYear; page.today; page.selected; if (page.feed) page.feed.events; return page.cells() }
                    Item {
                        required property var modelData
                        width: grid.cell; height: 20
                        Rectangle {
                            anchors.centerIn: parent
                            width: 19; height: 19; radius: 9.5
                            color: parent.modelData.isToday ? Look.red : Look.surface2
                            visible: parent.modelData.isToday || parent.modelData.isSelected
                        }
                        Rectangle {   // has events
                            visible: parent.modelData.hasEvents && !parent.modelData.isToday
                            width: 3; height: 3; radius: 1.5
                            color: Look.red
                            opacity: 0.7
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.selected = parent.modelData.date
                        }
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.day
                            font.pixelSize: Look.fs(11); font.weight: parent.modelData.isToday ? Font.DemiBold : Font.Normal
                            font.features: Look.tnum
                            color: parent.modelData.isToday ? Look.inverse : parent.modelData.inMonth ? Look.text : Look.text3
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }

        // Hairline between the two halves.
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: Look.hairline
        }

        // ---------------- Selected day and its events: the wide side ----------------
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // "Wednesday  9 December" on one line; the width never changes the grid.
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: page.selected.getDate()
                    font.pixelSize: Look.fs(30); font.weight: Font.Light; font.letterSpacing: -0.8
                    font.features: Look.tnum
                    color: Look.text
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        Layout.fillWidth: true
                        text: page.selected.toLocaleDateString(Qt.locale(), "dddd").toUpperCase()
                        font.pixelSize: Look.fs(11); font.weight: Font.DemiBold; font.letterSpacing: 0.6
                        color: Look.red
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.selected.toLocaleDateString(Qt.locale(), "MMMM yyyy") + " · Week " + page.isoWeek(page.selected)
                        font.pixelSize: Look.fs(12)
                        color: Look.text2
                        elide: Text.ElideRight
                    }
                }
            }

            ListView {
                id: events
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 8
                clip: true
                spacing: 5
                model: page.dayEvents
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                // Nothing on this day / not connected.
                Text {
                    visible: page.dayEvents.length === 0
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.topMargin: 4
                    text: !page.hasFeed ? "Add your calendar in the widget's settings → Connections"
                        : page.feed.loading && page.feed.lastFetch === 0 ? "Loading…"
                        : page.feed.errors.length && page.feed.events.length === 0 ? "Couldn't load: " + page.feed.errors[0]
                        : "No events"
                    font.pixelSize: Look.fs(12); color: Look.text3
                    wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                }
                delegate: Rectangle {
                    id: ev
                    required property var modelData
                    width: events.width
                    height: 38
                    radius: 10
                    color: Look.surface1
                    border.width: Look.glass ? 1 : 0
                    border.color: Look.paneEdge
                    Rectangle {   // calendar colour bar
                        anchors.left: parent.left; anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3; height: parent.height - 16; radius: 1.5
                        color: Look.red
                    }
                    Text {
                        id: evTime
                        anchors.left: parent.left; anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: 122
                        text: ev.modelData.allDay ? "All day" : page.timeOf(ev.modelData.start) + " – " + page.timeOf(ev.modelData.end)
                        font.pixelSize: Look.fs(11); font.features: Look.tnum
                        color: Look.text2
                        elide: Text.ElideRight
                    }
                    Text {
                        anchors.left: evTime.right; anchors.leftMargin: 8
                        anchors.right: join.visible ? join.left : parent.right; anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: ev.modelData.title + (ev.modelData.location && !ev.modelData.join ? "  ·  " + ev.modelData.location : "")
                        font.pixelSize: Look.fs(13); font.weight: Font.Medium
                        color: Look.text
                        elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText
                    }
                    PillButton {
                        id: join
                        visible: ev.modelData.join.length > 0
                        anchors.right: parent.right; anchors.rightMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Join"; primary: true; accent: Look.blue
                        pillHeight: 24; pixelSize: 11
                        onClicked: Qt.openUrlExternally(ev.modelData.join)
                    }
                }
            }
        }
    }
}
