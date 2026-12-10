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
        }
        helper.run(args, function (r) {
            if (mine !== ai.serial) return
            ai.busy = false
            var l = ai.messages.slice()
            if (!r || r.error) l.push({ role: "error", content: r ? r.error : "no answer" })
            else { l.push({ role: "assistant", content: r.text || "(empty answer)" }); ai.answered(r.text || "") }
            ai.messages = l
        })
    }

    function clear() { serial++; busy = false; messages = [] }
}
