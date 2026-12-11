import QtQuick
import org.kde.plasma.plasmoid

// Assistant: a short conversation with the AI client chosen in Settings → Connections.
// Lives in main.qml so the conversation survives switching tabs.
Item {
    id: ai
    visible: false; width: 0; height: 0

    required property var helper
    property var messages: []        // [{ role: "user"|"assistant"|"error", content }]
    property bool busy: false
    property int serial: 0           // ignore answers to a conversation that was cleared

    readonly property bool apiMode: Plasmoid.configuration.assistantMode === 1
    readonly property string label: apiMode
        ? (Plasmoid.configuration.assistantModel || "Local model")
        : (Plasmoid.configuration.assistantCommand.trim().split(/\s+/)[0] || "claude")

    // Claude Code keeps a real session (so it can be opened in a terminal or the desktop app).
    readonly property bool isClaude: !apiMode && /(^|\/)claude$/.test(Plasmoid.configuration.assistantCommand.trim().split(/\s+/)[0] || "claude")
    property string sessionId: newId()
    property bool sessionLive: false     // true once Claude has answered under sessionId
    function newId() {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, function (ch) {
            var r = Math.random() * 16 | 0
            return (ch === "x" ? r : (r & 0x3 | 0x8)).toString(16)
        })
    }
    function openIn(where, callback) {
        if (!sessionLive) return
        helper.run(["open", "--where", where, "--session", sessionId, "--folder", Plasmoid.configuration.assistantFolder,
                    "--cmd", Plasmoid.configuration.assistantCommand.trim() || "claude"], function (r) {
            if (callback) callback(r)
        })
    }

    // Open a new terminal tab: run = "shell" or "claude"; folder "" = home.
    function terminal(run, folder, callback) {
        helper.run(["term", "--run", run, "--folder", folder || "",
                    "--cmd", Plasmoid.configuration.assistantCommand.trim() || "claude"], function (r) { if (callback) callback(r) })
    }

    signal answered(string text)

    function send(text) {
        text = String(text).trim()
        if (!text.length || busy) return
        var list = messages.slice()
        list.push({ role: "user", content: text })
        messages = list
        busy = true
        var mine = ++serial
        var convo = list.filter(function (m) { return m.role !== "error" })
                        .map(function (m) { return { role: m.role, content: m.content } })
        var c = Plasmoid.configuration
        var args = ["ask", "--mode", apiMode ? "api" : "cmd", "--messages", JSON.stringify(convo)]
        if (apiMode) {
            args.push("--url", c.assistantUrl.trim(), "--model", c.assistantModel.trim(),
                      "--token", (c.assistantToken.trim() || c.localServerToken.trim()))
        } else {
            args.push("--cmd", c.assistantCommand.trim() || "claude -p")
            if (isClaude) args.push("--session", sessionId, "--resume", sessionLive ? "1" : "0",
                                    "--permission", c.assistantPermission, "--folder", c.assistantFolder,
                                    "--claude-model", c.claudeModel)
        }
        helper.run(args, function (r) {
            if (mine !== ai.serial) return
            ai.busy = false
            var l = ai.messages.slice()
            if (!r || r.error) l.push({ role: "error", content: r ? r.error : "no answer" })
            else {
                l.push({ role: "assistant", content: r.text || "(empty answer)" })
                if (r.session) ai.sessionLive = true
                ai.answered(r.text || "")
            }
            ai.messages = l
        })
    }

    function clear() { serial++; busy = false; messages = []; sessionId = newId(); sessionLive = false }
}
