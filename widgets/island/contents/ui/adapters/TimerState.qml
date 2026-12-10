// TimerState — focus timer and daily reminders. Lives in main.qml so it keeps
// running while the popup is closed. Reminders are saved in the widget config as JSON.
// (Written by Claude: OpenCode task 11 timed out.)

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.notification as KNotification

Item {
    id: timerState
    visible: false
    width: 0
    height: 0

    // ---- focus timer ----
    property int durationMs: 0
    property int remainingMs: 0
    property bool running: false
    property double endsAt: 0

    // Focus cycles (Isle's Focus page): focus → break → idle.
    property string phase: "idle"           // idle | focus | break
    property int workMin: Plasmoid.configuration.focusWorkMin
    property int breakMin: Plasmoid.configuration.focusBreakMin
    function startFocus() { phase = "focus"; start(workMin * 60000) }
    function setWork(m) { Plasmoid.configuration.focusWorkMin = Math.max(1, Math.min(120, m)) }
    function setBreak(m) { Plasmoid.configuration.focusBreakMin = Math.max(1, Math.min(60, m)) }

    signal timerFinished()
    signal reminderDue(string label)

    function start(ms) {
        durationMs = ms
        endsAt = Date.now() + ms
        remainingMs = ms
        running = true
    }
    function pause() {
        if (!running) return
        remainingMs = Math.max(0, endsAt - Date.now())
        running = false
    }
    function resume() {
        if (running || remainingMs <= 0) return
        endsAt = Date.now() + remainingMs
        running = true
    }
    function reset() {
        phase = "idle"
        running = false
        remainingMs = 0
        durationMs = 0
    }

    Timer {
        interval: 1000
        repeat: true
        running: timerState.running
        onTriggered: {
            timerState.remainingMs = Math.max(0, timerState.endsAt - Date.now())
            if (timerState.remainingMs === 0) {
                timerState.running = false
                var was = timerState.phase
                timerState.timerFinished()
                var at = Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
                if (was === "focus") {
                    timerState.notifyDesktop("Break time", at)
                    timerState.phase = "break"
                    timerState.start(timerState.breakMin * 60000)
                } else {
                    timerState.notifyDesktop(was === "break" ? "Back to work" : "Timer finished", at)
                    timerState.phase = "idle"
                }
            }
        }
    }

    // ---- reminders ----
    property var reminders: []
    property string lastFiredKey: ""

    function save() {
        Plasmoid.configuration.reminders = JSON.stringify(reminders)
    }
    function addReminder(time, label) {
        if (reminders.length >= 5) return
        var list = reminders.slice()
        list.push({ time: time, label: label || "Reminder" })
        list.sort(function (a, b) { return a.time < b.time ? -1 : a.time > b.time ? 1 : 0 })
        reminders = list
        save()
    }
    function removeReminder(index) {
        var list = reminders.slice()
        list.splice(index, 1)
        reminders = list
        save()
    }
    function checkReminders() {
        var now = new Date()
        var hm = Qt.formatTime(now, "HH:mm")
        for (var i = 0; i < reminders.length; i++) {
            var r = reminders[i]
            if (r.time !== hm) continue
            var key = Qt.formatDate(now, "yyyy-MM-dd") + " " + hm + " " + r.label
            if (key === lastFiredKey) continue
            lastFiredKey = key
            reminderDue(r.label)
            notifyDesktop(r.label, hm)
        }
    }

    Timer {
        interval: 15000
        repeat: true
        running: timerState.reminders.length > 0
        onTriggered: timerState.checkReminders()
    }

    Component.onCompleted: {
        try {
            var parsed = JSON.parse(Plasmoid.configuration.reminders || "[]")
            reminders = Array.isArray(parsed) ? parsed : []
        } catch (e) {
            reminders = []
        }
    }

    // ---- desktop notification ----
    KNotification.Notification {
        id: desktopNote
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "chronometer"
    }
    function notifyDesktop(title, text) {
        desktopNote.title = title
        desktopNote.text = text
        desktopNote.sendEvent()
    }
}
