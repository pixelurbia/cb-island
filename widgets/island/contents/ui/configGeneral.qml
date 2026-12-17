import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import "adapters"

KCMUtils.SimpleKCM {
    id: page
    property int cfg_islandScreen
    property var screenList: []
    property var extras: null           // island-helper.py extras-status
    property bool installing: false
    property string extrasNote: ""
    function checkExtras() { helper.run(["extras-status"], function (r) { page.extras = r && !r.error ? r : ({ pcb: false, panelCmd: false, diagnose: false }) }) }

    // Screens as Plasma numbers them, named from Qt's list by matching position.
    Helper { id: helper }
    Component.onCompleted: { checkExtras(); loadScreens() }
    function loadScreens() { helper.run(["screens"], function (r) {
        if (!r || !r.screens) return
        var qs = Qt.application.screens, list = []
        for (var i = 0; i < r.screens.length; i++) {
            var s = r.screens[i], name = ""
            for (var j = 0; j < qs.length; j++)
                if (qs[j].virtualX === s.x && qs[j].virtualY === s.y) name = qs[j].name
            list.push({ value: s.id,
                        text: i18n("Screen %1", s.id) + (s.primary ? " (" + i18n("primary") + ")" : "") + (name ? " · " + name : "") + " · " + s.w + "×" + s.h })
        }
        page.screenList = list
    }) }
    property alias cfg_peekNotifications: peekNotifications.checked
    property alias cfg_notificationButtons: notificationButtons.checked
    property alias cfg_peekTrackChange: peekTrackChange.checked
    property alias cfg_peekVolume: peekVolume.checked
    property alias cfg_peekCapsLock: peekCapsLock.checked
    property alias cfg_islandOnlyNotifications: islandOnly.checked
    property alias cfg_peekDurationMs: peekDurationMs.value
    property alias cfg_defaultPage: defaultPage.currentIndex
    property alias cfg_hoverOpen: hoverOpen.currentIndex
    property alias cfg_hoverOpenDelay: hoverOpenDelay.value
    property alias cfg_hoverCloseDelay: hoverCloseDelay.value
    property alias cfg_rememberPage: rememberPage.checked
    property alias cfg_wheelTabs: wheelTabs.checked
    property alias cfg_lyricsEnabled: lyricsEnabled.checked
    property alias cfg_movePlasmaPopups: movePlasmaPopups.checked
    property var cfg_ignoredApps: []
    property var cfg_ignoredAppsDefault: []

    Kirigami.FormLayout {

        QQC2.ComboBox {
            id: screenBox
            visible: page.screenList.length > 1
            Kirigami.FormData.label: i18n("Show on monitor:")
            textRole: "text"; valueRole: "value"
            model: page.screenList
            onModelChanged: currentIndex = Math.max(0, indexOfValue(page.cfg_islandScreen))
            onActivated: page.cfg_islandScreen = currentValue
        }

        QQC2.CheckBox {
            id: peekNotifications
            text: i18n("Peek for new notifications")
            Kirigami.FormData.label: i18n("Peeks:")
        }

        QQC2.CheckBox {
            id: notificationButtons
            text: i18n("Show buttons on notifications (Mark read, Reply…)")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("When on, a notification with buttons stays on the island until you pick one. Off, it leaves after the usual time like any other. Claude Code approvals always show their buttons.")
        }

        QQC2.CheckBox {
            id: peekTrackChange
            text: i18n("Peek when the song changes")
            Kirigami.FormData.label: ""
        }

        QQC2.CheckBox {
            id: peekVolume
            text: i18n("Peek when the volume changes")
        }

        QQC2.CheckBox {
            id: peekCapsLock
            text: i18n("Peek when Caps Lock changes")
        }
        QQC2.CheckBox {
            id: islandOnly
            text: i18n("Show notifications only on the island (turns off Plasma's popups)")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            visible: islandOnly.checked
            text: i18n("This keeps Plasma in Do Not Disturb, which hides its popups and sounds; notifications still reach the island and the history. The bell on the island's Notifications tab is the island's own Do Not Disturb. Untick to get Plasma's popups back.")
        }

        QQC2.SpinBox {
            id: peekDurationMs
            from: 2000
            to: 10000
            stepSize: 500
            Kirigami.FormData.label: i18n("Peek duration (ms)")
        }

        QQC2.ComboBox {
            id: hoverOpen
            Kirigami.FormData.label: i18n("Pointing at the pill:")
            model: [i18n("Does nothing (click to open)"), i18n("Opens the island"), i18n("Shows the tab dock")]
        }
        QQC2.Label {
            visible: hoverOpen.currentIndex > 0
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: hoverOpen.currentIndex === 2
                ? i18n("The pill grows into a row of tabs; pick one to open it. It closes when the pointer leaves, unless you click inside.")
                : i18n("It closes again when the pointer leaves, unless you click inside it (then it stays open like a normal click).")
        }
        QQC2.SpinBox {
            id: hoverOpenDelay
            visible: hoverOpen.currentIndex > 0
            Kirigami.FormData.label: i18n("Open after:")
            from: 0; to: 2000; stepSize: 50
            textFromValue: function (v) { return v + " ms" }
            valueFromText: function (t) { return parseInt(t) || 250 }
        }
        QQC2.SpinBox {
            id: hoverCloseDelay
            visible: hoverOpen.currentIndex > 0
            Kirigami.FormData.label: i18n("Close after leaving:")
            from: 100; to: 3000; stepSize: 50
            textFromValue: function (v) { return v + " ms" }
            valueFromText: function (t) { return parseInt(t) || 400 }
        }
        Item { Kirigami.FormData.isSection: true }
        QQC2.ComboBox {
            id: defaultPage
            model: [i18n("Media"), i18n("Calendar"), i18n("Timer"), i18n("Notifications")]
            Kirigami.FormData.label: i18n("Default page")
        }

        QQC2.CheckBox {
            id: rememberPage
            text: i18n("Reopen on the last page")
            Kirigami.FormData.label: i18n("Pages:")
        }

        QQC2.CheckBox {
            id: wheelTabs
            text: i18n("Mouse wheel changes tabs")
        }

        QQC2.CheckBox {
            id: lyricsEnabled
            text: i18n("Show synced lyrics")
            Kirigami.FormData.label: i18n("Lyrics:")
        }

        QQC2.Label {
            text: i18n("Sends the song title, artist, album and length to lrclib.net.")
            wrapMode: Text.Wrap
            opacity: 0.7
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        }

        QQC2.CheckBox {
            id: movePlasmaPopups
            text: i18n("Show Plasma notification popups at the top, on the pill's side")
            Kirigami.FormData.label: i18n("Popups:")
        }

        QQC2.TextField {
            placeholderText: "org.telegram.desktop, ..."
            text: cfg_ignoredApps.join(", ")
            onTextEdited: {
                cfg_ignoredApps = text.split(",").map(s => s.trim()).filter(s => s.length);
            }
            Kirigami.FormData.label: i18n("Ignored apps")
        }

        // ---------------- Extras: what a .plasmoid file doesn't carry ----------------
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Extras")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Installed from a file or the KDE Store, the island leaves out a few optional parts. Each one installs with one click.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Proton calendar bridge:")
            spacing: Kirigami.Units.smallSpacing
            QQC2.Label {
                text: !page.extras ? i18n("Checking…")
                    : page.extras.pcb ? "✓ " + i18n("Installed") + (page.extras.pcbVersion ? " (" + page.extras.pcbVersion + ")" : "")
                    : i18n("Not installed")
            }
            QQC2.Button {
                visible: page.extras !== null && !page.extras.pcb
                enabled: !page.installing
                text: page.installing ? i18n("Installing…") : i18n("Install")
                icon.name: "download"
                onClicked: {
                    page.installing = true
                    page.extrasNote = i18n("Downloading the bridge from GitHub (about 25 MB)…")
                    helper.run(["bridge-install"], function (r) {
                        page.installing = false
                        page.extrasNote = !r || r.error ? "✗ " + (r ? r.error : i18n("no answer"))
                            : r.note ? "⚠ " + r.note
                            : "✓ " + i18n("Installed. Next: Connections → Proton Calendar → Sign in…")
                        page.checkExtras()
                    })
                }
            }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Only needed for Proton calendars (ICS links work without it). Downloads the bridge made for this version from the CB Island releases on GitHub, checks it against the release's checksums, and puts it in ~/.local/bin/pcb. You sign in to Proton yourself afterwards; the island never sees your password.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Top panel command:")
            QQC2.Label {
                text: !page.extras ? "" : page.extras.panelCmd
                      ? "✓ cb-island-panel"
                      : i18n("Not installed (it's added the first time the island sets itself up)")
            }
        }
        QQC2.Button {
            Kirigami.FormData.label: i18n("Something wrong?")
            text: i18n("Run a system check…")
            icon.name: "tools-report-bug"
            enabled: page.extras !== null && page.extras.diagnose
            onClicked: helper.run(["diagnose"], function (r) {
                page.extrasNote = r && r.error ? "✗ " + r.error : i18n("The check is running in a terminal window.")
            })
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            opacity: 0.7
            text: page.extras && !page.extras.diagnose
                  ? i18n("Installed with install.sh: run ./diagnose.sh in the cb-island folder instead.")
                  : i18n("Opens a terminal that checks what the island needs (Plasma, Python, the panel) and says what's missing.")
        }
        QQC2.Label {
            visible: page.extrasNote.length > 0
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            text: page.extrasNote
        }
    }
}
