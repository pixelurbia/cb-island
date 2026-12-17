import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import "adapters"

KCMUtils.SimpleKCM {
    id: page
    property alias cfg_protonCalendar: proton.checked
    property alias cfg_calendarUrls: urls.text
    property alias cfg_calendarWebUrl: webUrl.text
    property alias cfg_eventAlertMinutes: alertMinutes.value
    property alias cfg_weatherPlace: weatherPlace.text
    property alias cfg_claudeApprovals: claudeApprovals.checked
    property alias cfg_claudeApprovalWait: claudeApprovalWait.value
    property alias cfg_weatherUnits: weatherUnits.currentIndex
    property alias cfg_usageClaude: usageClaude.checked
    property alias cfg_usageOpenCode: usageOpenCode.checked
    property alias cfg_usageBlockBudgetK: blockBudget.value
    property alias cfg_usageWeekBudgetK: weekBudget.value
    property alias cfg_usageLocal: usageLocal.checked
    property alias cfg_localServers: localServers.text
    property alias cfg_localServerToken: serverToken.text
    property alias cfg_claudeDir: claudeDir.text
    property alias cfg_opencodeDir: opencodeDir.text
    property alias cfg_assistantMode: assistantMode.currentIndex
    property alias cfg_assistantCommand: assistantCommand.text
    property alias cfg_assistantUrl: assistantUrl.text
    property alias cfg_assistantModel: assistantModel.text
    property alias cfg_assistantToken: assistantToken.text
    property alias cfg_askHeight: askHeight.value
    property string cfg_assistantPermission
    property alias cfg_assistantFolder: assistantFolder.text
    property string cfg_claudeModel
    property string askStatus: ""

    Helper { id: helper }
    property string calStatus: ""
    property var bridge: null          // island-helper.py bridge-status
    property string bridgeNote: ""
    function checkBridge() {
        helper.run(["bridge-status"], function (r) {
            page.bridge = r && !r.error ? r : { state: "stopped", message: r ? r.error : "no answer" }
            if (page.bridge.state === "ready") page.bridgeNote = ""
        })
    }
    function bridgeRun(args, busy) {
        page.bridgeNote = busy
        helper.run(args, function (r) {
            page.bridgeNote = r && r.error ? "✗ " + r.error : ""
            page.checkBridge()
        })
    }
    Component.onCompleted: checkBridge()
    property string usageStatus: ""

    Kirigami.FormLayout {
        // ---------------- Proton Calendar (through the bridge) ----------------
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Proton Calendar")
        }
        QQC2.CheckBox {
            id: proton
            Kirigami.FormData.label: i18n("Proton account:")
            text: i18n("Show my Proton calendars")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Uses CB Island's bridge (pcb), which signs in to Proton, decrypts your calendars on this computer and keeps them in sync. It reads every event, including ones share links leave out, and lets you add events from the Calendar tab. You type your Proton password into the bridge in a terminal window; the island never sees it.")
        }
        RowLayout {
            enabled: proton.checked
            QQC2.Label {
                text: !page.bridge ? i18n("Checking…")
                    : page.bridge.state === "ready" ? "✓ " + page.bridge.message
                    : page.bridge.state === "missing" ? "✗ " + i18n("The bridge isn't installed")
                    : (page.bridge.state === "attention" ? "⚠ " : "✗ ") + page.bridge.message
                wrapMode: Text.Wrap
                Layout.maximumWidth: Kirigami.Units.gridUnit * 16
            }
        }
        RowLayout {
            enabled: page.bridge !== null && (proton.checked || page.bridge.state === "missing")
            QQC2.Button {
                visible: page.bridge !== null && page.bridge.state === "missing"
                text: i18n("Install the bridge")
                icon.name: "download"
                onClicked: page.bridgeRun(["bridge-install"], i18n("Downloading the bridge from GitHub (about 25 MB)…"))
            }
            QQC2.Button {
                visible: page.bridge !== null && page.bridge.state === "stopped"
                text: i18n("Start the bridge")
                icon.name: "media-playback-start"
                onClicked: page.bridgeRun(["bridge-start"], i18n("Starting…"))
            }
            QQC2.Button {
                visible: page.bridge !== null && page.bridge.state !== "stopped" && page.bridge.state !== "missing"
                text: page.bridge && page.bridge.state !== "signed-out" ? i18n("Sign in again…") : i18n("Sign in…")
                icon.name: "im-user-online"
                onClicked: {
                    page.bridgeNote = i18n("Finish signing in in the terminal window, then press Check.")
                    helper.run(["bridge-login"], function (r) { if (r && r.error) page.bridgeNote = "✗ " + r.error })
                }
            }
            QQC2.Button {
                visible: page.bridge !== null && (page.bridge.state === "ready" || page.bridge.state === "attention")
                text: i18n("Sign out")
                icon.name: "system-log-out"
                onClicked: page.bridgeRun(["bridge-logout"], i18n("Signing out…"))
            }
            QQC2.Button {
                text: i18n("Check")
                icon.name: "view-refresh"
                onClicked: page.checkBridge()
            }
        }
        QQC2.Label {
            visible: page.bridgeNote.length > 0
            text: page.bridgeNote
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            opacity: 0.8
        }

        // ---------------- Other calendars: share / ICS links ----------------
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Calendar links")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            text: i18n("Any calendar's .ics or webcal link, one per line. A Proton Calendar share link works too, without the bridge, but leaves some events out: calendar.proton.me → Settings → Calendars → Share → \"Share with anyone\" → Create link (full view).")
        }
        QQC2.TextArea {
            id: urls
            Kirigami.FormData.label: i18n("Calendar links:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.preferredHeight: Kirigami.Units.gridUnit * 4
            placeholderText: "https://calendar.proton.me/api/calendar/v1/url/…/calendar.ics?CacheKey=…&PassphraseKey=…"
            wrapMode: TextEdit.WrapAnywhere
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Anyone with a link can read that calendar, so keep it private. It is stored in Plasma's widget settings file in your home folder and is only sent to Proton.")
        }
        RowLayout {
            QQC2.Button {
                text: i18n("Test calendars")
                icon.name: "view-refresh"
                enabled: urls.text.trim().length > 0 || proton.checked
                onClicked: {
                    page.calStatus = i18n("Checking…")
                    helper.run(["calendar"].concat(proton.checked ? ["--proton"] : []).concat(urls.text.split(/\s+/).filter(function (u) { return u.length > 8 })), function (r) {
                        if (!r || r.error) { page.calStatus = "✗ " + (r ? r.error : "no answer"); return }
                        var msg = r.events.length + " " + i18n("events found")
                        if (r.errors.length) msg += " — " + r.errors.join("; ")
                        page.calStatus = (r.errors.length ? "⚠ " : "✓ ") + msg
                    })
                }
            }
            QQC2.Label { text: page.calStatus; wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 16 }
        }
        QQC2.TextField {
            id: webUrl
            Kirigami.FormData.label: i18n("Open in browser:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            placeholderText: i18n("Automatic (Proton, Google, Outlook, iCloud, Fastmail, Zoho, Nextcloud)")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("The web address the Calendar tab's browser button opens. Leave it empty to use Proton Calendar (with the bridge) or the site your first calendar link comes from.")
        }
        QQC2.SpinBox {
            id: alertMinutes
            Kirigami.FormData.label: i18n("Alert before events (min):")
            from: 0; to: 60
        }

        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Weather") }
        QQC2.TextField {
            id: weatherPlace
            Kirigami.FormData.label: i18n("Town:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            placeholderText: i18n("e.g. Portland, Oregon  or  45.52, -122.68")
        }
        QQC2.ComboBox {
            id: weatherUnits
            Kirigami.FormData.label: i18n("Units:")
            model: [i18n("From your region"), i18n("°C, km/h"), i18n("°F, mph")]
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("The Weather tab uses Open-Meteo (free, no account). Only this town name, or its coordinates, is sent.")
        }

        // ---------------- Claude Code approvals ----------------
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Claude Code approvals")
        }
        QQC2.CheckBox {
            id: claudeApprovals
            Kirigami.FormData.label: i18n("Approvals:")
            text: i18n("Answer Claude Code's permission prompts from the island")
        }
        QQC2.SpinBox {
            id: claudeApprovalWait
            enabled: claudeApprovals.checked
            Kirigami.FormData.label: i18n("Then ask in the terminal after:")
            from: 10; to: 600; stepSize: 10
            textFromValue: function (v) { return v + " s" }
            valueFromText: function (t) { return parseInt(t) || 60 }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("When Claude Code is about to ask \"may I use this tool?\", the island pops up with Allow, Deny and Ask in terminal. Allow is for that one request only. If you don't answer in time, or there's no desktop (ssh), the terminal asks as usual. This adds a hook to ~/.claude/settings.json (a backup is kept the first time) and removes it again when you turn this off.")
        }

        // ---------------- Ask (AI client) ----------------
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Ask tab: AI client")
        }
        QQC2.ComboBox {
            id: assistantMode
            Kirigami.FormData.label: i18n("Send prompts to:")
            model: [i18n("A command-line client"), i18n("An OpenAI-compatible server (LM Studio, Ollama…)")]
        }
        QQC2.TextField {
            id: assistantCommand
            visible: assistantMode.currentIndex === 0
            Kirigami.FormData.label: i18n("Command:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: "claude -p"
        }
        QQC2.Label {
            visible: assistantMode.currentIndex === 0
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Your prompt is added as the last argument (never through a shell). Examples: \"claude -p\" (Claude Code), \"opencode run\", \"gemini -p\", \"ollama run llama3\". Claude Code runs in your home folder with its normal permissions and uses your Claude plan.")
        }
        QQC2.TextField {
            id: assistantUrl
            visible: assistantMode.currentIndex === 1
            Kirigami.FormData.label: i18n("Server:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: "http://localhost:1234/v1"
        }
        QQC2.TextField {
            id: assistantModel
            visible: assistantMode.currentIndex === 1
            Kirigami.FormData.label: i18n("Model:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18n("Blank = the server's loaded model")
        }
        Kirigami.PasswordField {
            id: assistantToken
            visible: assistantMode.currentIndex === 1
            Kirigami.FormData.label: i18n("API token:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18n("Blank = use the local server token below")
        }
        QQC2.ComboBox {
            id: assistantPermission
            visible: assistantMode.currentIndex === 0
            Kirigami.FormData.label: i18n("Claude may:")
            textRole: "text"; valueRole: "value"
            model: [
                { text: i18n("Only answer (no file edits or commands)"), value: "" },
                { text: i18n("Edit files"), value: "acceptEdits" },
                { text: i18n("Act, with Claude Code's safety checks (auto)"), value: "auto" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_assistantPermission))
            onActivated: page.cfg_assistantPermission = currentValue
        }
        QQC2.ComboBox {
            id: claudeModel
            visible: assistantMode.currentIndex === 0
            Kirigami.FormData.label: i18n("Claude model:")
            textRole: "text"; valueRole: "value"
            model: [
                { text: i18n("Claude Code's default"), value: "" },
                { text: "Fable", value: "fable" },
                { text: "Opus", value: "opus" },
                { text: "Sonnet", value: "sonnet" },
                { text: "Haiku", value: "haiku" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_claudeModel))
            onActivated: page.cfg_claudeModel = currentValue
        }
        QQC2.TextField {
            id: assistantFolder
            visible: assistantMode.currentIndex === 0
            Kirigami.FormData.label: i18n("Working folder:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18n("Blank = your home folder (e.g. ~/Documents/project)")
        }
        QQC2.SpinBox {
            id: askHeight
            Kirigami.FormData.label: i18n("Ask tab height (px):")
            from: 236; to: 1400; stepSize: 20
            QQC2.ToolTip.text: i18n("You can also drag the handle at the bottom of the Ask tab.")
            QQC2.ToolTip.visible: hovered
        }
        RowLayout {
            QQC2.Button {
                text: i18n("Test")
                icon.name: "dialog-messages"
                onClicked: {
                    page.askStatus = i18n("Asking…")
                    var args = ["ask", "--mode", assistantMode.currentIndex === 1 ? "api" : "cmd",
                                "--messages", JSON.stringify([{ role: "user", content: "Reply with just the word: ready" }])]
                    if (assistantMode.currentIndex === 1)
                        args.push("--url", assistantUrl.text.trim(), "--model", assistantModel.text.trim(),
                                  "--token", assistantToken.text.trim() || serverToken.text.trim())
                    else
                        args.push("--cmd", assistantCommand.text.trim() || "claude -p")
                    helper.run(args, function (r) {
                        page.askStatus = !r ? "✗ no answer" : r.error ? "✗ " + r.error : "✓ " + (r.model ? r.model + ": " : "") + String(r.text).slice(0, 80)
                    })
                }
            }
            QQC2.Label { text: page.askStatus; wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 16 }
        }

        // ---------------- AI usage ----------------
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("AI agent usage")
        }
        QQC2.CheckBox {
            id: usageClaude
            Kirigami.FormData.label: i18n("Show:")
            text: i18n("Claude Code")
        }
        QQC2.TextField {
            id: claudeDir
            Kirigami.FormData.label: i18n("Claude Code folder:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            enabled: usageClaude.checked
            placeholderText: i18n("Automatic ($CLAUDE_CONFIG_DIR, ~/.claude, ~/.config/claude)")
        }
        QQC2.CheckBox {
            id: usageOpenCode
            text: i18n("OpenCode")
        }
        QQC2.TextField {
            id: opencodeDir
            Kirigami.FormData.label: i18n("OpenCode data folder:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            enabled: usageOpenCode.checked
            placeholderText: i18n("Automatic (~/.local/share/opencode)")
        }
        QQC2.CheckBox {
            id: usageLocal
            text: i18n("Local LLM servers (LM Studio, Ollama): show the loaded model")
        }
        QQC2.TextField {
            id: localServers
            Kirigami.FormData.label: i18n("Server addresses:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            enabled: usageLocal.checked
            placeholderText: "http://localhost:1234, http://localhost:11434"
        }
        Kirigami.PasswordField {
            id: serverToken
            Kirigami.FormData.label: i18n("Server API token:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            enabled: usageLocal.checked
            placeholderText: i18n("Only if the server asks for one (LM Studio → Developer → API tokens)")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Usage is counted from the agents' own log files on this computer; nothing is sent anywhere. Local servers are only asked which model is loaded, and only at local addresses; the token is stored in Plasma's widget settings. Anthropic doesn't publish plan limits in tokens, so set your own budgets to get bars and 80 % / 95 % alerts (0 = no budget).")
        }
        QQC2.SpinBox {
            id: blockBudget
            Kirigami.FormData.label: i18n("5-hour budget (thousand tokens):")
            from: 0; to: 100000; stepSize: 100
        }
        QQC2.SpinBox {
            id: weekBudget
            Kirigami.FormData.label: i18n("Weekly budget (thousand tokens):")
            from: 0; to: 1000000; stepSize: 1000
        }
        RowLayout {
            QQC2.Button {
                text: i18n("Read usage now")
                icon.name: "view-refresh"
                onClicked: {
                    page.usageStatus = i18n("Reading…")
                    var a = ["usage"]
                    if (usageClaude.checked && claudeDir.text.trim()) a.push("--claude-dir", claudeDir.text.trim())
                    if (usageOpenCode.checked && opencodeDir.text.trim()) a.push("--opencode-dir", opencodeDir.text.trim())
                    if (usageLocal.checked) {
                        var tok = serverToken.text.trim()
                        var list = localServers.text.split(/[\s,]+/).filter(function (u) { return u.length > 6 })
                        if (list.length) a.push("--servers", list.map(function (u) { return tok ? u + "|" + tok : u }).join(","))
                    }
                    helper.run(a, function (r) {
                        if (!r || r.error) { page.usageStatus = "✗ " + (r ? r.error : "no answer"); return }
                        var parts = []
                        if (r.claude.available) parts.push("Claude Code: " + Math.round(r.claude.blockTokens / 1000) + "K in this 5-hour window, " + Math.round(r.claude.weekTokens / 1000) + "K this week")
                        else parts.push("Claude Code: no logs found")
                        if (r.opencode.available) parts.push("OpenCode: " + r.opencode.weekMessages + " replies this week")
                        else parts.push("OpenCode: no data found in " + r.opencode.dir)
                        for (var i = 0; i < (r.servers || []).length; i++) {
                            var sv = r.servers[i]
                            parts.push(sv.kind + " (" + sv.url + "): " + (sv.state === "running" ? (sv.models.length ? sv.models.join(", ") : "running, no model loaded")
                                                                           : sv.state === "locked" ? "running, needs an API token" : sv.detail || "not running"))
                        }
                        page.usageStatus = "✓ " + parts.join("\n")
                    })
                }
            }
            QQC2.Label { text: page.usageStatus; wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 16 }
        }
    }
}
