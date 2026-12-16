.pragma library
// The island's tabs, in their default order. The island and Settings → Tabs both use this list.
// Order and hidden tabs are saved as comma-separated ids (tabOrder, hiddenTabs); per-tab heights as JSON (tabHeights).

var ALL = [
    { id: "search", label: "Search", icon: "search-symbolic" },
    { id: "media", label: "Music", icon: "emblem-music-symbolic" },
    { id: "lyrics", label: "Lyrics", icon: "view-media-lyrics", note: "when lyrics are on" },
    { id: "notifications", label: "Notifications", icon: "notifications-symbolic" },
    { id: "focus", label: "Focus", icon: "chronometer-symbolic" },
    { id: "todo", label: "Reminders", icon: "checkbox-symbolic" },
    { id: "calendar", label: "Calendar", icon: "view-calendar-symbolic" },
    { id: "weather", label: "Weather", icon: "weather-few-clouds-symbolic" },
    { id: "system", label: "System", icon: "speedometer-symbolic" },
    { id: "controls", label: "Controls", icon: "configure-symbolic" },
    { id: "clipboard", label: "Clipboard", icon: "edit-paste-symbolic" },
    { id: "shelf", label: "Shelf", icon: "folder-download-symbolic" },
    { id: "ask", label: "Ask", icon: "dialog-messages-symbolic" },
    { id: "usage", label: "AI Usage", icon: "office-chart-bar-symbolic", note: "when usage tracking is on" }
]

var MIN_HEIGHT = 236
var DEFAULT_HEIGHT = 236
var DEFAULT_HEIGHTS = { controls: 340, clipboard: 300, search: 330, calendar: 264 }    // tabs that start taller

function defaultHeight(id) { return DEFAULT_HEIGHTS[id] || DEFAULT_HEIGHT }

function ids(s) {
    return String(s || "").split(",").map(function (x) { return x.trim() }).filter(function (x) { return x.length > 0 })
}

function defaultIndex(id) {
    for (var i = 0; i < ALL.length; i++) if (ALL[i].id === id) return i
    return ALL.length
}

// Sort tabs (objects with .id) by the saved order; tabs not in it keep their default place after.
function sorted(tabs, orderStr) {
    var order = ids(orderStr)
    function rank(t) {
        var i = order.indexOf(t.id)
        return i >= 0 ? i : order.length + defaultIndex(t.id)
    }
    return tabs.slice().sort(function (a, b) { return rank(a) - rank(b) })
}

// The tabs to show: sorted, hidden ones removed. Never empty: if all are hidden the first one stays.
function arrange(tabs, orderStr, hiddenStr) {
    var hidden = ids(hiddenStr)
    var s = sorted(tabs, orderStr)
    var shown = s.filter(function (t) { return hidden.indexOf(t.id) < 0 })
    return shown.length ? shown : s.slice(0, 1)
}

function parseHeights(json) {
    try { var m = JSON.parse(json || "{}"); return (m && typeof m === "object") ? m : {} } catch (e) { return {} }
}
