import QtQuick
import org.kde.plasma.plasmoid

// UsageFeed: AI agent usage from local logs (Claude Code transcripts, OpenCode's database).
// Polls every minute while the Usage tab is open, every 10 minutes otherwise.
Item {
    id: usage
    visible: false; width: 0; height: 0

    required property var helper
    property bool active: false                       // Usage tab open
    readonly property bool wanted: Plasmoid.configuration.usageClaude || Plasmoid.configuration.usageOpenCode || Plasmoid.configuration.usageLocal
    property var servers: []                          // [{ url, kind, state: running|locked|offline, models: [], detail }]
    property var claude: null
    property var opencode: null
    property string error: ""
    property double updated: 0

    readonly property real blockBudget: Plasmoid.configuration.usageBlockBudgetK * 1000
    readonly property real weekBudget: Plasmoid.configuration.usageWeekBudgetK * 1000
    readonly property real blockPct: claude && blockBudget > 0 ? claude.blockTokens / blockBudget : -1
    readonly property real weekPct: claude && weekBudget > 0 ? claude.weekTokens / weekBudget : -1
    property int warned: 0                            // highest warning level announced this window (80 / 95)

    signal limitWarning(int level, string what)

    function refresh() {
        if (!wanted) return
        helper.run(usage.args(), function (r) {
            if (!r || r.error) { usage.error = r ? r.error : "no answer"; return }
            usage.error = ""
            usage.claude = r.claude
            usage.opencode = r.opencode
            usage.servers = r.servers || []
            usage.updated = Date.now()
            var p = Math.max(usage.blockPct, usage.weekPct)
            var level = p >= 0.95 ? 95 : p >= 0.8 ? 80 : 0
            if (level > usage.warned) usage.limitWarning(level, usage.blockPct >= usage.weekPct ? "5-hour" : "weekly")
            usage.warned = level
        })
    }

    // Helper arguments from the settings (folders blank = find them automatically).
    function args() {
        var c = Plasmoid.configuration, a = ["usage"]
        if (c.claudeDir.trim()) a.push("--claude-dir", c.claudeDir.trim())
        if (c.opencodeDir.trim()) a.push("--opencode-dir", c.opencodeDir.trim())
        if (c.usageLocal) {
            var tok = c.localServerToken.trim()
            var list = c.localServers.split(/[\s,]+/).filter(function (u) { return u.length > 6 })
            if (list.length) a.push("--servers", list.map(function (u) { return tok ? u + "|" + tok : u }).join(","))
        }
        return a
    }

    // "4.2M", "380K"
    function short(n) {
        if (n >= 1e6) return (n / 1e6).toFixed(n >= 1e7 ? 0 : 1) + "M"
        if (n >= 1e3) return Math.round(n / 1e3) + "K"
        return String(Math.round(n))
    }

    onActiveChanged: if (active) refresh()
    onWantedChanged: refresh()
    Component.onCompleted: refresh()
    Timer { interval: usage.active ? 60000 : 600000; repeat: true; running: usage.wanted; onTriggered: usage.refresh() }
}
