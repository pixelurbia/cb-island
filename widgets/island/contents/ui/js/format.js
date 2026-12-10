// format.js — time formatting, truncation helpers
// Used by CompactIsland, MediaPage, CalendarPage, TimerPage

.pragma library

/**
 * Format milliseconds to MM:SS or HH:MM
 */
function formatTime(ms, showSeconds) {
    showSeconds = showSeconds || false
    var totalSec = Math.floor(ms / 1000)
    var h = Math.floor(totalSec / 3600)
    var m = Math.floor((totalSec % 3600) / 60)
    var s = totalSec % 60

    if (h > 0) {
        return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }
    if (showSeconds) {
        return m + ":" + (s < 10 ? "0" : "") + s
    }
    return m + ":" + (s < 10 ? "0" : "") + s
}

/**
 * Format a Date to 12-hour or 24-hour string
 */
function formatClock(date, use24h) {
    use24h = use24h || false
    var h = date.getHours()
    var m = date.getMinutes()

    if (use24h) {
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m
    }

    var ampm = h >= 12 ? "PM" : "AM"
    h = h % 12 || 12
    return h + ":" + (m < 10 ? "0" : "") + m + " " + ampm
}

/**
 * Truncate text to maxChars with ellipsis
 */
function truncate(text, maxChars) {
    maxChars = maxChars || 30
    if (!text || text.length <= maxChars) return text
    return text.substring(0, maxChars - 1) + "…"
}

/**
 * Get week number from a Date
 */
function getWeekNumber(date) {
    var d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()))
    var dayNum = d.getUTCDay() || 7
    d.setUTCDate(d.getUTCDate() + 4 - dayNum)
    var yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1))
    return Math.ceil((((d - yearStart) / 86400000) + 1) / 7)
}
