import QtQuick
import org.kde.plasma.plasmoid

// CalendarFeed: events from the Proton bridge (pcb, bridge/ in this repo) and/or ICS links.
// Refreshes every 15 minutes, raises `eventSoon` a few minutes before an event starts and
// `signInNeeded` once when the bridge's Proton session ends.
Item {
    id: feed
    visible: false; width: 0; height: 0

    required property var helper
    readonly property var urls: Plasmoid.configuration.calendarUrls.split(/\s+/).filter(function (u) { return u.length > 8 })
    readonly property bool proton: Plasmoid.configuration.protonCalendar
    readonly property bool enabled_: urls.length > 0 || proton
    property var protonState: null   // { state: missing|stopped|signed-out|ready|attention, address, message }
    property var calendars: []       // Proton calendars: [{ href, name, color, writable }]
    readonly property var writableCalendars: calendars.filter(function (c) { return c.writable })
    property bool signInAsked: false

    property var events: []          // [{ title, start: Date, end: Date, allDay, location, join, calendar }]
    property var errors: []
    property bool loading: false
    property bool cached: false
    property double lastFetch: 0     // ms; 0 = never
    property var alerted: ({})       // event keys already announced

    signal eventSoon(var event)
    signal signInNeeded(string message)

    function refresh() {
        if (!enabled_) { events = []; errors = []; return }
        if (loading) return
        loading = true
        helper.run(["calendar"].concat(proton ? ["--proton"] : []).concat(urls), function (r) {
            loading = false
            lastFetch = Date.now()
            if (!r || r.error) {
                errors = [r ? r.error : "no answer"]
                console.warn("CB Island calendar:", errors[0])
                retry.start()
                return
            }
            console.log("CB Island calendar:", r.events.length, "events", (r.errors || []).join("; "))
            if ((r.errors || []).length) retry.start()
            events = r.events.map(function (e) {
                return { title: e.title, start: new Date(e.start), end: new Date(e.end), allDay: e.allDay,
                         location: e.location, join: e.join, calendar: e.calendar, color: e.color || "" }
            })
            protonState = r.proton || null
            calendars = r.calendars || []
            if (protonState && protonState.state === "signed-out") {
                if (!signInAsked) { signInAsked = true; signInNeeded(protonState.message) }
            } else if (protonState && protonState.state === "ready") {
                signInAsked = false
            }
            errors = r.errors || []
            cached = !!r.cached
        })
    }

    function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    function eventsOn(day) {
        var d0 = new Date(day.getFullYear(), day.getMonth(), day.getDate()), d1 = new Date(d0.getTime() + 86400000)
        return events.filter(function (e) { return e.start < d1 && e.end > d0 })
    }
    function hasEvents(day) { return eventsOn(day).length > 0 }

    function check() {
        var lead = Plasmoid.configuration.eventAlertMinutes * 60000
        if (lead <= 0) return
        var now = Date.now()
        for (var i = 0; i < events.length; i++) {
            var e = events[i]
            if (e.allDay) continue
            var dtMs = e.start.getTime() - now
            var key = e.title + "@" + e.start.getTime()
            if (dtMs > 0 && dtMs <= lead && !alerted[key]) {
                alerted[key] = true
                eventSoon(e)
            }
        }
    }

    // Add an event to a Proton calendar: ev = { calendar: href, title, start: Date, end: Date, allDay, location, notes }
    function addEvent(ev, callback) {
        function iso(d) { return Qt.formatDateTime(d, "yyyy-MM-ddTHH:mm:ss") }   // local time, no zone
        var a = ["bridge-add", "--calendar", ev.calendar || "", "--title", ev.title, "--start", iso(ev.start),
                 "--end", ev.end ? iso(ev.end) : "", "--all-day", ev.allDay ? "1" : "0",
                 "--location", ev.location || "", "--notes", ev.notes || "",
                 "--repeat", ev.repeat || "", "--repeat-count", ev.repeatCount ? String(ev.repeatCount) : "",
                 "--repeat-until", ev.repeatUntil || "", "--alarm", ev.alarm !== undefined && ev.alarm !== null ? String(ev.alarm) : ""]
        helper.run(a, function (r) {
            if (r && r.ok) refreshSoon.start()
            if (callback) callback(r || { error: "no answer" })
        })
    }
    function signIn(callback) { helper.run(["bridge-login"], function (r) { watchSignIn.count = 0; watchSignIn.start(); if (callback) callback(r) }) }

    onUrlsChanged: refresh()
    onProtonChanged: refresh()
    Component.onCompleted: refresh()
    // Open the tab with stale data → fetch again.
    function refreshIfStale() { if (enabled_ && Date.now() - lastFetch > 120000) refresh() }

    Timer { interval: 15 * 60000; repeat: true; running: feed.enabled_; onTriggered: feed.refresh() }
    Timer { id: retry; interval: 2 * 60000; onTriggered: feed.refresh() }    // after a failure
    Timer { id: refreshSoon; interval: 1500; onTriggered: feed.refresh() }    // after adding an event
    // After opening the sign-in terminal: look every 10 s for 5 minutes until the bridge is signed in.
    Timer {
        id: watchSignIn
        property int count: 0
        interval: 10000; repeat: true
        onTriggered: {
            if (++count > 30) { stop(); return }
            feed.helper.run(["bridge-status"], function (r) {
                if (r && (r.state === "ready" || r.state === "attention")) { watchSignIn.stop(); feed.refresh() }
            })
        }
    }
    Timer { interval: 30000; repeat: true; running: feed.enabled_ && feed.events.length > 0; onTriggered: feed.check() }
}
