import QtQuick
import org.kde.plasma.plasmoid
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../parts"
import "../theme"

// CalendarPage: today on the left, a compact month grid on the right (today = red circle).
Item {
    id: page

    property var feed: null                 // CalendarFeed (Proton etc.), may be null
    readonly property bool hasFeed: feed !== null && feed.enabled_
    property date today: new Date()
    property date selected: new Date()
    Component.onCompleted: { if (feed) feed.refreshIfStale(); if (canAdd) pickDefaultCal() }
    readonly property var dayEvents: { if (!hasFeed) return []; feed.events; return feed.eventsOn(selected) }
    function timeOf(d) { return Qt.formatTime(d, Qt.locale().timeFormat(Locale.ShortFormat)) }
    property int shownMonth: today.getMonth()
    property int shownYear: today.getFullYear()
    readonly property int firstDow: Qt.locale().firstDayOfWeek % 7   // 0 = Sunday

    // ---- Add event (Proton calendars through the bridge) ----
    readonly property bool canAdd: hasFeed && feed.writableCalendars.length > 0
    // The calendar's website, for "Open in browser": your own address (Settings → Connections), else
    // Proton Calendar when the bridge is on, else guessed from the first calendar link.
    readonly property string webUrl: {
        var own = String(Plasmoid.configuration.calendarWebUrl || "").trim()
        if (own.length) return /^https?:\/\//i.test(own) ? own : "https://" + own
        if (Plasmoid.configuration.protonCalendar) return "https://calendar.proton.me"
        var first = String(Plasmoid.configuration.calendarUrls || "").split(/\s+/).filter(function (u) { return u.length > 8 })[0] || ""
        var known = [[/calendar\.proton\.me/i, "https://calendar.proton.me"],
                     [/google\.com/i, "https://calendar.google.com"],
                     [/outlook\.live\.com/i, "https://outlook.live.com/calendar"],
                     [/outlook\.office(365)?\.com/i, "https://outlook.office.com/calendar"],
                     [/icloud\.com/i, "https://www.icloud.com/calendar"],
                     [/fastmail/i, "https://app.fastmail.com/calendar"],
                     [/zoho\./i, "https://calendar.zoho.com"],
                     [/nextcloud|remote\.php\/dav/i, first.replace(/^webcal:/i, "https:").replace(/\/remote\.php\/dav.*$/i, "/apps/calendar")]]
        for (var i = 0; i < known.length; i++) if (known[i][0].test(first)) return known[i][1]
        return ""
    }
    readonly property bool signedOut: hasFeed && feed.protonState !== null && feed.protonState.state === "signed-out"
    property bool adding: false
    property bool addAllDay: false
    property int addCal: 0
    property string addError: ""
    property bool saving: false
    // More options (the slider icon): repeat, how many days, reminder, notes.
    property bool addMore: false
    property string addRepeat: ""             // "" | daily | weekdays | weekly | biweekly | monthly | monthly-nth | yearly
    property int addRepeatCount: 0            // 0 = for ever (Proton: at most 49)
    property int addDays: 1                   // all-day events: how many days
    property var addAlarm: null               // minutes before the start; null = the calendar's default
    readonly property var repeatChoices: [
        { id: "", label: "Once" }, { id: "daily", label: "Daily" }, { id: "weekdays", label: "Weekdays" },
        { id: "weekly", label: "Weekly" }, { id: "biweekly", label: "Every 2 weeks" },
        { id: "monthly", label: "Monthly" }, { id: "monthly-nth", label: nthLabel(selected) }, { id: "yearly", label: "Yearly" }]
    readonly property var alarmChoices: addAllDay
        ? [{ v: null, label: "Default" }, { v: -540, label: "9:00 that day" }, { v: 900, label: "9:00 the day before" },
           { v: 9540, label: "A week before" }]
        : [{ v: null, label: "Default" }, { v: 0, label: "At the start" }, { v: 10, label: "10 min" }, { v: 30, label: "30 min" },
           { v: 60, label: "1 hour" }, { v: 1440, label: "1 day" }]
    function nthLabel(d) {   // "Monthly, 3rd Sat" / "Monthly, last Sat"
        var n = Math.floor((d.getDate() - 1) / 7) + 1
        return "Monthly, " + (n === 5 ? "last" : ["1st", "2nd", "3rd", "4th"][n - 1]) + " " + d.toLocaleDateString(Qt.locale(), "ddd")
    }
    function parseTime(t) {   // "9", "930", "9:30", "14.30" → minutes, or -1
        var m = String(t).trim().match(/^([01]?\d|2[0-3])(?:[:.]?([0-5]\d))?$/)
        return m ? parseInt(m[1]) * 60 + (m[2] ? parseInt(m[2]) : 0) : -1
    }
    function at(mins) { return new Date(selected.getFullYear(), selected.getMonth(), selected.getDate(), Math.floor(mins / 60), mins % 60) }
    function startAdding() {
        var now = new Date(), next = Math.min(23 * 60, (now.getHours() + 1) * 60)
        addTitle.text = ""; addLocation.text = ""
        addStart.text = ("0" + Math.floor(next / 60)).slice(-2) + ":00"
        addEnd.text = ("0" + Math.floor(Math.min(next + 60, 23 * 60 + 59) / 60)).slice(-2) + (next + 60 > 23 * 60 + 59 ? ":59" : ":00")
        addAllDay = false; addError = ""
        addMore = false; addRepeat = ""; addRepeatCount = 0; addDays = 1; addAlarm = null; addNotes.text = ""
        // Typed something like "9-10:30 Standup" in the quick field? Carry it over.
        var q = quickField.text.trim()
        var m = q.match(/^([01]?\d|2[0-3])(?:[:.]([0-5]\d))?(?:\s*[-–]\s*([01]?\d|2[0-3])(?:[:.]([0-5]\d))?)?\s+(.+)$/)
        if (m && !m[2] && m[3] === undefined) m = null
        if (m) {
            var two = function (n) { return ("0" + n).slice(-2) }
            addStart.text = two(parseInt(m[1])) + ":" + (m[2] || "00")
            addEnd.text = m[3] !== undefined ? two(parseInt(m[3])) + ":" + (m[4] || "00")
                                            : two(Math.min(23, parseInt(m[1]) + 1)) + ":" + (m[2] || "00")
            addTitle.text = m[5].trim()
        } else if (q) addTitle.text = q
        adding = true
        addTitle.forceActiveFocus()
    }
    // Quick add from the pill: "Dentist", "14:30 Dentist" or "9-10:30 Standup".
    // With a start time it lasts an hour unless an end is given; without one it's all day.
    // A bare hour counts only in a range ("9-10 X"), so "3 kids party" stays a title.
    function quickAdd() {
        var t = quickField.text.trim()
        if (!t) { startAdding(); return }
        var m = t.match(/^([01]?\d|2[0-3])(?:[:.]([0-5]\d))?(?:\s*[-–]\s*([01]?\d|2[0-3])(?:[:.]([0-5]\d))?)?\s+(.+)$/)
        if (m && !m[2] && m[3] === undefined) m = null
        var ev = { calendar: feed.writableCalendars[addCal] ? feed.writableCalendars[addCal].href : "", title: t, allDay: true, start: at(0), end: null }
        if (m) {
            var s0 = parseInt(m[1]) * 60 + (m[2] ? parseInt(m[2]) : 0)
            var s1 = m[3] !== undefined ? parseInt(m[3]) * 60 + (m[4] ? parseInt(m[4]) : 0) : Math.min(s0 + 60, 23 * 60 + 59)
            if (s1 <= s0) { quickError = "The end is before the start"; return }
            ev = { calendar: ev.calendar, title: m[5].trim(), allDay: false, start: at(s0), end: at(s1) }
        }
        quickSaving = true; quickError = ""
        feed.addEvent(ev, function (r) {
            quickSaving = false
            if (r.error) quickError = "Couldn't add: " + r.error
            else quickField.text = ""
        })
    }
    property bool quickSaving: false
    property string quickError: ""
    function pickDefaultCal() {
        var d = feed ? feed.writableCalendars.findIndex(function (c) { return c.name === "My calendar" }) : -1
        addCal = Math.max(0, d)
    }
    onCanAddChanged: if (canAdd) pickDefaultCal()
    onAddAllDayChanged: addAlarm = null

    function saveEvent() {
        var title = addTitle.text.trim()
        if (!title) { addError = "Give it a title"; return }
        var s0 = parseTime(addStart.text), s1 = parseTime(addEnd.text)
        if (!addAllDay && (s0 < 0 || s1 < 0)) { addError = "Times look like 9:30 or 14:00"; return }
        if (!addAllDay && s1 === s0) { addError = "The start and end are the same"; return }
        if (addRepeat === "weekdays" && (selected.getDay() === 0 || selected.getDay() === 6)) {
            addError = "\"Weekdays\" has to start on a weekday"; return
        }
        var cal = feed.writableCalendars[addCal]
        // An end before the start runs past midnight (22:00 – 01:00).
        var end = addAllDay ? new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() + addDays)
                            : (s1 > s0 ? at(s1) : new Date(at(s1).getTime() + 86400000))
        saving = true; addError = ""
        feed.addEvent({
            calendar: cal ? cal.href : "", title: title, allDay: addAllDay,
            start: addAllDay ? at(0) : at(s0), end: end, location: addLocation.text.trim(),
            notes: addNotes.text.trim(), repeat: addRepeat, repeatCount: addRepeat ? addRepeatCount : 0,
            alarm: addAlarm
        }, function (r) {
            saving = false
            if (r.error) addError = "Couldn't add: " + r.error
            else adding = false
        })
    }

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
                    color: Look.brand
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
                        width: grid.cell; height: 23          // 2 px more breathing room above and below than the circle
                        Rectangle {
                            anchors.centerIn: parent
                            width: 19; height: 19; radius: 9.5
                            color: parent.modelData.isToday ? Look.brand : Look.surface2
                            visible: parent.modelData.isToday || parent.modelData.isSelected
                        }
                        Rectangle {   // has events
                            visible: parent.modelData.hasEvents && !parent.modelData.isToday
                            width: 3; height: 3; radius: 1.5
                            color: Look.brand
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
                        color: Look.brand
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
                PillButton {
                    visible: page.signedOut
                    text: "Sign in"; icon: "im-user-online"
                    primary: true; accent: Look.blue
                    pillHeight: 24; pixelSize: 11
                    onClicked: page.feed.signIn()
                }
                IconButton {
                    visible: page.webUrl.length > 0
                    size: 26; iconSize: 14
                    icon: "internet-web-browser-symbolic"
                    tip: "Open the full calendar in your browser"
                    onClicked: Qt.openUrlExternally(page.webUrl)
                }
            }

            // ---------------- Add event form (replaces the list while open) ----------------
            // The day is the one picked in the month on the left. The slider icon shows more options:
            // how many days, repeat, reminder and notes.
            Flickable {
                id: formFlick
                visible: page.adding
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 8
                clip: true
                contentHeight: form.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: form
                width: formFlick.width
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 10
                        color: Look.surface1
                        border.width: Look.panes ? 1 : 0
                        border.color: Look.paneEdge
                        QQC2.TextField {
                            id: addTitle
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8
                            placeholderText: "Title"
                            placeholderTextColor: Look.text3
                            color: Look.text
                            font.pixelSize: Look.fs(13); font.weight: Font.Medium
                            background: null; leftPadding: 0
                            onAccepted: page.saveEvent()
                            Keys.onEscapePressed: page.adding = false
                        }
                    }
                    IconButton {
                        size: 30; iconSize: 15
                        icon: "configure"
                        filled: page.addMore; fillColor: Look.brand
                        tip: page.addMore ? "Fewer options" : "More options: repeat, several days, reminder, notes"
                        onClicked: page.addMore = !page.addMore
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: page.selected.toLocaleDateString(Qt.locale(), "ddd d MMM")
                        font.pixelSize: Look.fs(12); font.weight: Font.Medium; color: Look.text
                    }
                    Rectangle {
                        id: addStartBox
                        visible: !page.addAllDay
                        Layout.preferredWidth: 58; Layout.preferredHeight: 26
                        radius: 8; color: Look.surface1
                        QQC2.TextField {
                            id: addStart
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                            color: Look.text; font.pixelSize: Look.fs(12); font.features: Look.tnum
                            background: null; leftPadding: 0
                            inputMethodHints: Qt.ImhPreferNumbers
                            onAccepted: page.saveEvent()
                            Keys.onEscapePressed: page.adding = false
                        }
                    }
                    Text { visible: !page.addAllDay; text: "–"; color: Look.text2; font.pixelSize: Look.fs(12) }
                    Rectangle {
                        id: addEndBox
                        visible: !page.addAllDay
                        Layout.preferredWidth: 58; Layout.preferredHeight: 26
                        radius: 8; color: Look.surface1
                        QQC2.TextField {
                            id: addEnd
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                            color: Look.text; font.pixelSize: Look.fs(12); font.features: Look.tnum
                            background: null; leftPadding: 0
                            inputMethodHints: Qt.ImhPreferNumbers
                            onAccepted: page.saveEvent()
                            Keys.onEscapePressed: page.adding = false
                        }
                    }
                    Text {   // 22:00 – 01:00 runs into the next day
                        visible: !page.addAllDay && page.parseTime(addEnd.text) >= 0
                                 && page.parseTime(addEnd.text) < page.parseTime(addStart.text)
                        text: "next day"
                        font.pixelSize: Look.fs(10); color: Look.text3
                    }
                    PillButton {
                        text: "All day"
                        primary: page.addAllDay; accent: Look.brand
                        pillHeight: 26; pixelSize: 11
                        onClicked: page.addAllDay = !page.addAllDay
                    }
                    Item { Layout.fillWidth: true }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: 8
                    color: Look.surface1
                    QQC2.TextField {
                        id: addLocation
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8
                        placeholderText: "Location or meeting link (optional)"
                        placeholderTextColor: Look.text3
                        color: Look.text; font.pixelSize: Look.fs(12)
                        background: null; leftPadding: 0
                        onAccepted: page.saveEvent()
                        Keys.onEscapePressed: page.adding = false
                    }
                }

                // ---- More options ----
                GridLayout {
                    visible: page.addMore
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 10; rowSpacing: 6

                    Text {
                        visible: page.addAllDay
                        text: "Days"; font.pixelSize: Look.fs(11); color: Look.text2
                    }
                    RowLayout {
                        visible: page.addAllDay
                        spacing: 4
                        PillButton { text: "−"; pillHeight: 22; pixelSize: 12; enabled: page.addDays > 1; onClicked: page.addDays-- }
                        Text {
                            Layout.minimumWidth: 18; horizontalAlignment: Text.AlignHCenter
                            text: page.addDays; font.pixelSize: Look.fs(12); font.features: Look.tnum; color: Look.text
                        }
                        PillButton { text: "+"; pillHeight: 22; pixelSize: 12; enabled: page.addDays < 60; onClicked: page.addDays++ }
                        Text {
                            visible: page.addDays > 1
                            text: "until " + new Date(page.selected.getFullYear(), page.selected.getMonth(), page.selected.getDate() + page.addDays - 1)
                                             .toLocaleDateString(Qt.locale(), "ddd d MMM")
                            font.pixelSize: Look.fs(11); color: Look.text3
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignTop; Layout.topMargin: 4
                        text: "Repeat"; font.pixelSize: Look.fs(11); color: Look.text2
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: page.repeatChoices
                            PillButton {
                                required property var modelData
                                text: modelData.label
                                primary: page.addRepeat === modelData.id; accent: Look.brand
                                pillHeight: 22; pixelSize: 10
                                onClicked: page.addRepeat = modelData.id
                            }
                        }
                    }

                    Text {
                        visible: page.addRepeat.length > 0
                        text: "Ends"; font.pixelSize: Look.fs(11); color: Look.text2
                    }
                    RowLayout {
                        visible: page.addRepeat.length > 0
                        spacing: 4
                        PillButton {
                            text: "Never"
                            primary: page.addRepeatCount === 0; accent: Look.brand
                            pillHeight: 22; pixelSize: 10
                            onClicked: page.addRepeatCount = 0
                        }
                        PillButton {
                            text: "After"
                            primary: page.addRepeatCount > 0; accent: Look.brand
                            pillHeight: 22; pixelSize: 10
                            onClicked: if (page.addRepeatCount === 0) page.addRepeatCount = 10
                        }
                        PillButton {
                            text: "−"; pillHeight: 22; pixelSize: 12
                            enabled: page.addRepeatCount > 2
                            onClicked: page.addRepeatCount--
                        }
                        Text {
                            Layout.minimumWidth: 18; horizontalAlignment: Text.AlignHCenter
                            text: page.addRepeatCount > 0 ? page.addRepeatCount : "–"
                            font.pixelSize: Look.fs(12); font.features: Look.tnum; color: Look.text
                        }
                        PillButton {
                            text: "+"; pillHeight: 22; pixelSize: 12
                            enabled: page.addRepeatCount < 49
                            onClicked: page.addRepeatCount = Math.max(2, page.addRepeatCount + 1)
                        }
                        Text { text: "times"; font.pixelSize: Look.fs(11); color: Look.text3 }
                    }

                    Text {
                        Layout.alignment: Qt.AlignTop; Layout.topMargin: 4
                        text: "Reminder"; font.pixelSize: Look.fs(11); color: Look.text2
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: page.alarmChoices
                            PillButton {
                                required property var modelData
                                text: modelData.label
                                primary: page.addAlarm === modelData.v; accent: Look.brand
                                pillHeight: 22; pixelSize: 10
                                onClicked: page.addAlarm = modelData.v
                            }
                        }
                    }
                }
                Rectangle {
                    visible: page.addMore
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(26, addNotes.implicitHeight + 6)
                    radius: 8
                    color: Look.surface1
                    QQC2.TextArea {
                        id: addNotes
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8
                        placeholderText: "Notes (optional)"
                        placeholderTextColor: Look.text3
                        color: Look.text; font.pixelSize: Look.fs(12)
                        background: null; leftPadding: 0; topPadding: 5; bottomPadding: 5
                        wrapMode: TextEdit.Wrap
                        Keys.onEscapePressed: page.adding = false
                    }
                }

            }
            }
                RowLayout {
                    visible: page.adding
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 6
                    // Calendar: click to cycle through the ones the bridge can write to.
                    Rectangle {
                        id: calPick
                        readonly property var cal: page.hasFeed ? page.feed.writableCalendars[page.addCal] : null
                        readonly property bool many: page.hasFeed && page.feed.writableCalendars.length > 1
                        Layout.fillWidth: true
                        Layout.maximumWidth: calRow.implicitWidth + 20
                        Layout.preferredHeight: 26
                        radius: 13
                        color: calArea.containsMouse && many ? Look.surface2 : Look.surface1
                        Row {
                            id: calRow
                            anchors.left: parent.left; anchors.leftMargin: 10
                            anchors.right: parent.right; anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: calPick.cal && calPick.cal.color ? calPick.cal.color : Look.brand
                            }
                            Text {
                                width: Math.min(implicitWidth, calRow.width - 14)
                                text: calPick.cal ? calPick.cal.name : ""
                                font.pixelSize: Look.fs(11); color: Look.text
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            id: calArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: calPick.many
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.addCal = (page.addCal + 1) % page.feed.writableCalendars.length
                        }
                    }
                    Item { Layout.fillWidth: true }
                    PillButton { text: "Cancel"; pillHeight: 26; pixelSize: 11; onClicked: page.adding = false }
                    PillButton {
                        text: page.saving ? "Adding…" : "Add"
                        enabled: !page.saving
                        primary: true; accent: Look.brand
                        pillHeight: 26; pixelSize: 11
                        onClicked: page.saveEvent()
                    }
                }
                Text {
                    visible: page.adding && page.addError.length > 0
                    Layout.fillWidth: true
                    text: page.addError
                    color: Look.red
                    font.pixelSize: Look.fs(11)
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                }

            ListView {
                id: events
                visible: !page.adding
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
                        : page.signedOut && page.feed.events.length === 0 ? "Proton needs you to sign in again"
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
                    border.width: Look.panes ? 1 : 0
                    border.color: Look.paneEdge
                    Rectangle {   // calendar colour bar
                        anchors.left: parent.left; anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3; height: parent.height - 16; radius: 1.5
                        color: ev.modelData.color || Look.brand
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

            // ---------------- Quick add: type a title, press + ----------------
            Text {
                visible: page.canAdd && !page.adding && page.quickError.length > 0
                Layout.fillWidth: true
                Layout.topMargin: 4
                text: page.quickError
                color: Look.red
                font.pixelSize: Look.fs(11)
                elide: Text.ElideRight
            }
            Rectangle {
                id: quickPill
                visible: page.canAdd && !page.adding
                Layout.fillWidth: true
                Layout.topMargin: 6
                Layout.preferredHeight: 32
                radius: 16
                color: Look.surface1
                border.width: quickField.activeFocus ? 1 : (Look.panes ? 1 : 0)
                border.color: quickField.activeFocus ? Look.brand : Look.paneEdge
                readonly property var cal: page.hasFeed ? page.feed.writableCalendars[page.addCal] : null

                // Calendar dot: click to switch calendars.
                Rectangle {
                    id: quickDot
                    anchors.left: parent.left; anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 11
                    color: dotArea.containsMouse ? Look.surface2 : "transparent"
                    Rectangle {
                        anchors.centerIn: parent
                        width: 9; height: 9; radius: 4.5
                        color: quickPill.cal && quickPill.cal.color ? quickPill.cal.color : Look.brand
                    }
                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: page.hasFeed && page.feed.writableCalendars.length > 1
                        onClicked: page.addCal = (page.addCal + 1) % page.feed.writableCalendars.length
                    }
                    QQC2.ToolTip.visible: dotArea.containsMouse
                    QQC2.ToolTip.text: (quickPill.cal ? quickPill.cal.name : "") + (dotArea.enabled ? " · click to change" : "")
                }
                QQC2.TextField {
                    id: quickField
                    anchors.left: quickDot.right; anchors.leftMargin: 4
                    anchors.right: quickMore.left; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    placeholderText: "Add event · e.g. 14:30 Dentist"
                    placeholderTextColor: Look.text3
                    color: Look.text
                    font.pixelSize: Look.fs(12)
                    background: null; leftPadding: 0
                    selectionColor: Qt.rgba(1, 0.23, 0.19, 0.3)
                    enabled: !page.quickSaving
                    onAccepted: page.quickAdd()
                    onTextChanged: page.quickError = ""
                    Keys.onEscapePressed: text = ""
                }
                IconButton {
                    id: quickMore
                    anchors.right: quickPlus.left; anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    size: 24; iconSize: 13
                    icon: "configure"
                    tip: "More options: times, all day, repeat, reminder, notes"
                    onClicked: { page.startAdding(); page.addMore = true }
                }
                IconButton {
                    id: quickPlus
                    anchors.right: parent.right; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    size: 24; iconSize: 12
                    icon: "list-add-symbolic"
                    filled: true; fillColor: Look.brand
                    opacity: page.quickSaving ? 0.5 : 1
                    tip: quickField.text.trim() ? "Add to " + (quickPill.cal ? quickPill.cal.name : "Proton") : "New event…"
                    onClicked: if (!page.quickSaving) page.quickAdd()
                }
            }
        }
    }
}
