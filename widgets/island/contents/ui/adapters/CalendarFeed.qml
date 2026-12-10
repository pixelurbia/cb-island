import QtQuick
import org.kde.plasma.plasmoid

// CalendarFeed: events from ICS links (Proton Calendar "share with anyone" links work).
// Refreshes every 15 minutes, raises `eventSoon` a few minutes before an event starts.
Item {
    id: feed
    visible: false; width: 0; height: 0

    required property var helper
    readonly property var urls: Plasmoid.configuration.calendarUrls.split(/\s+/).filter(function (u) { return u.length > 8 })
    readonly property bool enabled_: urls.length > 0

    property var events: []          // [{ title, start: Date, end: Date, allDay, location, join, calendar }]
    property var errors: []
    property bool loading: false
    property bool cached: false
    property double lastFetch: 0     // ms; 0 = never
    property var alerted: ({})       // event keys already announced

    signal eventSoon(var event)

    function refresh() {
        if (!enabled_) { events = []; errors = []; return }
        if (loading) return
        loading = true
        helper.run(["calendar"].concat(urls), function (r) {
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
                         location: e.location, join: e.join, calendar: e.calendar }
            })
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

    onUrlsChanged: refresh()
    Component.onCompleted: refresh()
    // Open the tab with stale data → fetch again.
    function refreshIfStale() { if (enabled_ && Date.now() - lastFetch > 120000) refresh() }

    Timer { interval: 15 * 60000; repeat: true; running: feed.enabled_; onTriggered: feed.refresh() }
    Timer { id: retry; interval: 2 * 60000; onTriggered: feed.refresh() }    // after a failure
    Timer { interval: 30000; repeat: true; running: feed.enabled_ && feed.events.length > 0; onTriggered: feed.check() }
}
