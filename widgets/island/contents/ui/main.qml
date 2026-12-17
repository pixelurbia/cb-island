import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "adapters"
import "theme"

// main.qml: root of CB Island. Owns the adapters (media, notifications, timer, volume,
// Caps Lock, system stats, to-dos, lyrics), the peek queue and the island's state.

PlasmoidItem {
    id: root

    // "collapsed" | "peek" | "expanded". Not called `state`: every Item already has one.
    property string islandState: "collapsed"

    // ---- Shelf: files dropped on the pill or island ----
    function addToShelf(urls) {
        var a = []
        try { a = JSON.parse(Plasmoid.configuration.shelfItems || "[]") } catch (e) {}
        if (!Array.isArray(a)) a = []
        var added = 0
        for (var i = 0; i < urls.length; i++) {
            var u = String(urls[i])
            if (u.length && a.indexOf(u) < 0) { a.push(u); added++ }
        }
        Plasmoid.configuration.shelfItems = JSON.stringify(a)
        if (islandState === "expanded") { page = "shelf"; return }
        peekQueue.push({
            kind: "shelf", priority: 3,
            title: added === 1 ? "Added to the Shelf" : "Added " + added + " to the Shelf",
            detail: a.length + (a.length === 1 ? " item" : " items") + " on the Shelf",
            icon: "folder-download-symbolic",
            ttlMs: 2200, page: "shelf"
        })
    }

    // ---- Search: the widget's keyboard shortcut (Meta+Space by default) opens the Search tab ----
    function openSearch() {
        if (islandState === "expanded" && page === "search") { islandState = "collapsed"; return }
        peekQueue.clear()
        page = "search"
        islandState = "expanded"
    }
    Connections {
        target: Plasmoid
        function onActivated() { root.openSearch() }
    }
    Component.onCompleted: {
        // Give the widget Meta+Space once; after that whatever you set in its Keyboard Shortcuts settings stays.
        if (inPanel && !Plasmoid.configuration.searchShortcutSet) {
            if (!Plasmoid.globalShortcut || Plasmoid.globalShortcut.toString() === "") Plasmoid.globalShortcut = "Meta+Space"
            Plasmoid.configuration.searchShortcutSet = true
        }
    }

    // ---- Hover to open (Settings → General → "When you point at the pill"; off by default) ----
    readonly property string hoverMode: ["off", "open", "dock"][Plasmoid.configuration.hoverOpen] || "off"
    property bool pillHovered: false
    property bool hoverOpened: false        // opened by hovering: closes when the pointer leaves, until clicked
    property bool dockMode: false           // showing only the tab row
    Timer {
        id: hoverOpenTimer
        interval: Math.max(0, Plasmoid.configuration.hoverOpenDelay)
        onTriggered: {
            if (!root.pillHovered || root.islandState === "expanded" || root.hoverMode === "off") return
            peekQueue.clear()
            if (!Plasmoid.configuration.rememberPage) root.page = root.defaultPageId
            root.dockMode = root.hoverMode === "dock"
            root.hoverOpened = true
            root.islandState = "expanded"
        }
    }
    Timer {
        id: hoverCloseTimer
        interval: Math.max(100, Plasmoid.configuration.hoverCloseDelay)
        onTriggered: if (root.hoverOpened && root.islandState === "expanded"
                         && !root.pillHovered && !islandWindow.pointerInside) root.islandState = "collapsed"
    }
    onPillHoveredChanged: {
        if (hoverMode === "off") return
        if (pillHovered) {
            hoverCloseTimer.stop()
            if (islandState !== "expanded") hoverOpenTimer.restart()
        } else {
            hoverOpenTimer.stop()
            if (hoverOpened) hoverCloseTimer.restart()
        }
    }
    function pin() { hoverOpened = false; hoverCloseTimer.stop() }   // you used it: stays open like a click-open

    function toggle() {
        // Clicking the pill while it's open from a hover keeps it open (and shows the full island).
        if (islandState === "expanded" && (hoverOpened || dockMode)) { dockMode = false; pin(); return }
        if (islandState === "expanded") {
            islandState = "collapsed"
        } else {
            peekQueue.clear()
            if (!Plasmoid.configuration.rememberPage)
                root.page = root.defaultPageId
            islandState = "expanded"
        }
    }

    // No hover tooltip: it only said "CB Island", and its window could sit over the pill.
    toolTipMainText: ""
    toolTipSubText: ""

    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                    || Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // ---- Which monitor: the "Show on monitor" setting moves this widget's panel (Plasma scripting via the helper).
    readonly property int panelId: Plasmoid.containment ? Plasmoid.containment.id : -1
    readonly property int panelScreen: Plasmoid.containment ? Plasmoid.containment.screen : -1
    function syncScreen() {   // the setting shows where the panel really is
        if (inPanel && panelScreen >= 0 && Plasmoid.configuration.islandScreen !== panelScreen)
            Plasmoid.configuration.islandScreen = panelScreen
    }
    onPanelScreenChanged: syncScreen()
    Connections {
        target: Plasmoid.configuration
        function onIslandScreenChanged() {
            var want = Plasmoid.configuration.islandScreen
            if (!root.inPanel || want < 0 || want === root.panelScreen || root.panelId < 0) return
            helper.run(["move-screen", String(root.panelId), String(want)], function (r) {
                if (!r || r.error) { console.warn("CB Island: couldn't move to screen", want, r ? r.error : ""); root.syncScreen() }
            })
        }
    }

    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation

    // ---- Adapters ----
    Loader {
        id: mediaLoader
        source: "adapters/MediaAdapter.qml"
    }
    readonly property var media: mediaLoader.status === Loader.Ready ? mediaLoader.item : null

    Loader {
        id: notifyLoader
        source: "adapters/NotifyAdapter.qml"
    }
    readonly property var notify: notifyLoader.status === Loader.Ready ? notifyLoader.item : null

    Loader {
        id: fullscreenLoader
        source: "adapters/FullscreenWatcher.qml"
    }

    Loader {
        source: "adapters/PopupPosition.qml"
    }
    readonly property bool fullscreenActive: fullscreenLoader.item ? fullscreenLoader.item.fullscreenActive : false

    Loader {
        id: lyricsLoader
        active: Plasmoid.configuration.lyricsEnabled && root.media !== null
        source: "adapters/LyricsAdapter.qml"
        onLoaded: item.media = Qt.binding(function() { return root.media })
    }
    readonly property var lyrics: lyricsLoader.status === Loader.Ready ? lyricsLoader.item : null

    TimerState { id: timerState }
    TodoList { id: todoList }
    Binding { target: Look; property: "glass"; value: root.glassStyle > 0 && root.wallpaper.length > 0 }
    // The glass themes always show the blurred wallpaper (frosted), whatever "Island look" says.
    readonly property int glassStyle: Plasmoid.configuration.islandTheme >= 4 ? 1 : Plasmoid.configuration.glassStyle
    // Theme: 1 Pearl Frost, 2 Dusk Prism, 3 = Pearl Frost while the system colours are light, Dusk Prism
    // while they're dark (follows CB Monitor's day/night switch). 4 Prism Glass, 5 Halo Glass. 0 = your own colours.
    readonly property bool systemDark: Look.lum(Kirigami.Theme.backgroundColor) < 0.5
    readonly property int themeId: {
        var t = Plasmoid.configuration.islandTheme
        return t === 3 ? (systemDark ? 2 : 1) : (t === 1 || t === 2 || t === 4 || t === 5 ? t : 0)
    }
    Binding { target: Look; property: "theme"; value: root.themeId }
    // Prism Glass: each tab has its own accent; it eases across when you switch tabs.
    property color pageAccent: Look.accentFor(root.page)
    Behavior on pageAccent { ColorAnimation { duration: 280 } }
    Binding { target: Look; property: "pageAccent"; value: root.pageAccent }
    // User colours (empty = the default light look), or the theme's.
    Binding { target: Look; property: "island"; value: root.themeId ? Look.palettes[root.themeId][0] : (Plasmoid.configuration.islandColor || "#ffffff") }
    Binding { target: Look; property: "text"; value: root.themeId ? Look.palettes[root.themeId][1] : (Plasmoid.configuration.textColor || "#1c1c1e") }
    Binding { target: Look; property: "dark"; value: root.themeId === 4 ? Look.pageAccent : root.themeId ? Look.palettes[root.themeId][2] : (Plasmoid.configuration.accentColor || "#1c1c1e") }
    Binding { target: Look; property: "radiusIsland"; value: Math.max(0, Plasmoid.configuration.islandRadius) }
    Binding { target: Look; property: "radiusPill"; value: Math.max(0, Plasmoid.configuration.pillRadius) }
    Binding { target: Look; property: "fontScale"; value: Math.max(50, Plasmoid.configuration.textSize) / 100 }
    Binding { target: Look; property: "pillFontScale"; value: Math.max(50, Plasmoid.configuration.pillTextSize) / 100 }
    Helper { id: helper; Component.onCompleted: { root.syncScreen(); root.syncPanelHeight(); root.syncPanelAlign(); root.syncPanelHiding(); root.syncClaudeHook(false); root.firstRun() } }

    // First run from a .plasmoid file: dropped on the desktop or another panel, the island moves itself into its
    // own panel at the top (once; already at the top, it just remembers that).
    // Waits a few seconds so Plasma has placed the widget; the helper then asks Plasma where it really is.
    function firstRun() {
        // Installed from a file, an upgrade also updates the panel layout and cb-island-panel (no-op otherwise).
        if (Plasmoid.pluginName === "org.cbmonitor.island") helper.run(["refresh"], function (r) {})
        if (Plasmoid.configuration.setupDone || Plasmoid.pluginName !== "org.cbmonitor.island") return
        firstRunTimer.start()
    }
    Timer {
        id: firstRunTimer
        interval: 4000
        onTriggered: {
            if (Plasmoid.configuration.setupDone) return
            Plasmoid.configuration.setupDone = true
            if (Plasmoid.location === PlasmaCore.Types.TopEdge) return
            helper.run(["setup", String(Plasmoid.id)], function (r) { if (!r || r.error) console.warn("CB Island: setup failed:", r ? r.error : "") })
        }
    }

    // A taller pill needs a thicker panel: the panel is the pill height + 8 (at least the usual 38).
    function syncPanelHeight() {
        if (!inPanel || panelId < 0) return
        // A notch is the panel itself: exactly the pill height, joined to the top edge.
        var want = Plasmoid.configuration.pillStyle === 1 ? Math.max(24, Plasmoid.configuration.pillHeight)
                                                          : Math.max(38, Plasmoid.configuration.pillHeight + 8)
        helper.run(["panel-height", String(panelId), String(want)], function (r) {})
    }
    // Pill position along the top (Settings → Appearance): the panel's alignment. The gap from the screen
    // edge is transparent padding added by the island panel itself (Plasma ignores offsets on "fit" panels).
    // The island and its alerts are placed under the pill by Plasma, so they follow it.
    function syncPanelAlign() {
        if (!inPanel || panelId < 0) return
        var al = ["left", "center", "right"][Math.max(0, Math.min(2, Plasmoid.configuration.pillAlign))]
        helper.run(["panel-align", String(panelId), al], function (r) {})
    }
    // Settings → Appearance → Maximised windows: go under the island (the panel reserves no space) or stop below it.
    function syncPanelHiding() {
        if (!inPanel || panelId < 0) return
        helper.run(["panel-hiding", String(panelId), Plasmoid.configuration.windowsBelow === 1 ? "windowsgobelow" : "none"], function (r) {})
    }
    Connections {
        target: Plasmoid.configuration
        function onWindowsBelowChanged() { root.syncPanelHiding() }
        function onPillHeightChanged() { root.syncPanelHeight() }
        function onPillStyleChanged() { root.syncPanelHeight() }
        function onPillAlignChanged() { root.syncPanelAlign() }
        function onClaudeApprovalsChanged() { root.syncClaudeHook(true) }
        function onClaudeApprovalWaitChanged() { root.syncClaudeHook(false) }
    }
    // Claude Code approvals (Settings → Connections): add or remove the hook in ~/.claude/settings.json.
    // At start-up it is only refreshed when on (so the island never touches the file unless you asked).
    function syncClaudeHook(changed) {
        var on = Plasmoid.configuration.claudeApprovals
        if (!on && !changed) return
        helper.run(["claude-hook", on ? "on" : "off", String(Math.max(10, Plasmoid.configuration.claudeApprovalWait))], function (r) {})
    }
    CalendarFeed { id: calendarFeed; helper: helper }
    UsageFeed { id: usageFeed; helper: helper }
    Assistant { id: assistant; helper: helper }

    // Wallpaper for the glass look (looked up once, then every 10 minutes in case it changes).
    property string wallpaper: ""
    function findWallpaper() {
        if (root.glassStyle === 0) return
        helper.run(["wallpaper"], function (r) { if (r && r.path !== undefined) root.wallpaper = r.path })
    }
    Timer { interval: 600000; repeat: true; running: root.glassStyle > 0; triggeredOnStart: true; onTriggered: root.findWallpaper() }

    Loader { id: volumeLoader; source: "adapters/VolumeAdapter.qml" }
    readonly property var volume: volumeLoader.status === Loader.Ready ? volumeLoader.item : null
    Loader { id: keysLoader; source: "adapters/KeyStateAdapter.qml" }
    readonly property var keys: keysLoader.status === Loader.Ready ? keysLoader.item : null
    Loader { id: statsLoader; source: "adapters/SystemStats.qml" }
    readonly property var stats: statsLoader.status === Loader.Ready ? statsLoader.item : null

    // ---- PeekQueue ----
    PeekQueue {
        id: peekQueue
        suppressed: root.fullscreenActive || root.islandState === "expanded" || (root.notify !== null && root.notify.dnd)

        onShown: {
            if (root.islandState !== "expanded") {
                root.islandState = "peek"
            }
        }

        onHidden: {
            if (root.islandState === "peek") {
                root.islandState = "collapsed"
            }
        }
    }

    // ---- Page tracking ----
    readonly property string defaultPageId: ["media", "calendar", "focus", "notifications"][Plasmoid.configuration.defaultPage] || "media"
    property string page: defaultPageId

    onLyricsChanged: if (root.page === "lyrics" && root.lyrics === null) root.page = "media"


    // ---- Peek signal sources ----
    function showsButtons(appName) {
        return Plasmoid.configuration.notificationButtons
            || (appName === "Claude Code" && Plasmoid.configuration.claudeApprovals)
    }
    Connections {
        target: root.notify
        ignoreUnknownSignals: true

        function onNewNotification(appName, appIcon, summary, body, notificationId, desktopEntry, actions) {
            // Notifications with buttons pop up and stay until answered: Claude Code approvals always, other apps'
            // (Mark read, Reply…) only with Settings → General → Show buttons on notifications.
            var asks = actions && actions.length > 0 && root.showsButtons(appName)
            if ((Plasmoid.configuration.peekNotifications || asks)
                    && Plasmoid.configuration.ignoredApps.indexOf(desktopEntry) < 0) {
                peekQueue.push({
                    kind: "notification",
                    priority: asks ? 1 : 2,
                    title: Look.plain(summary) || appName,
                    detail: summary ? (Look.plain(body) || appName) : Look.plain(body),
                    icon: appIcon,
                    notificationId: notificationId,
                    actions: asks ? actions : [],
                    ttlMs: asks ? 0 : Plasmoid.configuration.peekDurationMs,
                    page: "notifications"
                })
            }
        }
        // A notification that was answered or closed elsewhere takes its alert with it.
        function onRecentChanged() {
            var c = peekQueue.current
            if (c && c.notificationId && c.actions && c.actions.length && !root.notify.has(c.notificationId))
                peekQueue.dismiss()
        }
    }

    Connections {
        target: root.media
        ignoreUnknownSignals: true

        function onTrackChangedExternally() {
            if (Plasmoid.configuration.peekTrackChange) {
                peekQueue.push({
                    kind: "track",
                    priority: 3,
                    title: root.media.title,
                    detail: root.media.artist,
                    icon: "media-playback-start-symbolic",
                    art: root.media.artUrl,
                    ttlMs: 4000,
                    page: "media"
                })
            }
        }
    }

    Connections {
        target: timerState
        ignoreUnknownSignals: true

        function onTimerFinished() {
            peekQueue.push({
                kind: "timer",
                priority: 1,
                title: timerState.phase === "break" ? "Break time" : timerState.phase === "idle" ? "Timer done" : "Back to work",
                detail: timerState.phase === "break" ? timerState.breakMin + " minutes, then back to focus" : "",
                icon: "chronometer-symbolic",
                accent: timerState.phase === "break" ? Look.green : Look.dark,
                status: "Open",
                ttlMs: 8000,
                page: "focus"
            })
        }

        function onReminderDue(label) {
            peekQueue.push({
                kind: "timer",
                priority: 1,
                title: label,
                detail: "Reminder",
                icon: "alarm-symbolic",
                accent: Look.orange,
                ttlMs: 0,
                page: "todo"
            })
        }
    }

    Connections {
        target: calendarFeed
        function onSignInNeeded(message) {
            peekQueue.push({
                kind: "signin", priority: 2,
                title: "Sign in to Proton again",
                detail: "Calendar can't update · click to sign in",
                icon: "view-calendar-symbolic",
                accent: Look.red,
                status: "Sign in",
                statusAccent: Look.blue,
                signIn: true,
                ttlMs: 15000, page: "calendar"
            })
        }
        function onEventSoon(e) {
            var mins = Math.max(1, Math.round((e.start.getTime() - Date.now()) / 60000))
            peekQueue.push({
                kind: "event", priority: 2,
                title: e.title,
                detail: "in " + mins + " min" + (e.location && !e.join ? " · " + e.location : ""),
                icon: "view-calendar-symbolic",
                accent: Look.red,
                status: e.join ? "Join" : "",
                join: e.join,
                statusAccent: Look.blue,
                ttlMs: 8000, page: "calendar"
            })
        }
    }

    Connections {
        target: usageFeed
        function onLimitWarning(level, what) {
            peekQueue.push({
                kind: "usage", priority: 2,
                title: "Claude Code at " + level + "%",
                detail: "of your " + what + " budget",
                icon: "office-chart-bar-symbolic",
                accent: level >= 95 ? Look.red : Look.orange,
                ttlMs: 8000, page: "usage"
            })
        }
    }

    Connections {
        target: root.volume
        ignoreUnknownSignals: true
        function onChangedByUser(percent, muted) {
            if (!Plasmoid.configuration.peekVolume) return
            peekQueue.push({
                kind: "volume", priority: 3,
                title: muted ? "Muted" : "Volume",
                detail: root.volume.deviceName,
                icon: muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic",
                value: muted ? 0 : Math.min(1, percent / 100),
                ttlMs: 1500, page: "media"
            })
        }
    }

    Connections {
        target: root.keys
        ignoreUnknownSignals: true
        function onCapsToggled(on) {
            if (!Plasmoid.configuration.peekCapsLock) return
            peekQueue.push({
                kind: "capslock", priority: 3,
                title: "Caps Lock",
                icon: "input-caps-on-symbolic",
                status: on ? "On" : "Off",
                accent: on ? Look.dark : undefined,
                ttlMs: 1500, page: root.page
            })
        }
    }

    // ---- Hide delays: let the island fade/shrink before its window goes away ----
    Timer { id: peekHide; interval: 320 }
    Timer { id: expandHide; interval: 320 }
    property string prevState: "collapsed"
    onIslandStateChanged: {
        if (prevState === "peek" && islandState !== "peek") peekHide.start()
        if (prevState === "expanded" && islandState !== "expanded") { expandHide.start(); hoverOpened = false; dockMode = false }
        prevState = islandState
    }

    // ---- Representations ----
    compactRepresentation: CompactIsland {
        id: pill
        expanded: root.islandState === "expanded"
        onClicked: root.toggle()
        onHoveredChanged: root.pillHovered = hovered
        onFilesDropped: function (urls) { root.addToShelf(urls) }
        media: root.media
        notify: root.notify
        timer: timerState
        glassStyle: root.glassStyle
        Component.onCompleted: { islandWindow.visualParent = pill; peekWindow.visualParent = pill }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredHeight: Kirigami.Units.gridUnit * 5
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 3

        CompactIsland {
            id: testPill
            anchors.centerIn: parent
            width: implicitWidth
            height: implicitHeight
            expanded: root.islandState === "expanded"
            onClicked: root.toggle()
            media: root.media
            notify: root.notify
            timer: timerState
            glassStyle: root.glassStyle
            Component.onCompleted: if (!root.inPanel) { islandWindow.visualParent = testPill; peekWindow.visualParent = testPill }
        }
    }

    // ---- IslandWindow ----
    IslandWindow {
        id: islandWindow
        location: root.inPanel ? Plasmoid.location : PlasmaCore.Types.Floating
        media: root.media
        notify: root.notify
        timer: timerState
        lyrics: root.lyrics
        volume: root.volume
        todo: todoList
        stats: root.stats
        calendar: calendarFeed
        usage: usageFeed
        assistant: assistant
        wallpaper: root.wallpaper
        page: root.page
        mode: root.islandState === "expanded" ? "expanded" : "hidden"
        visible: root.islandState === "expanded" || expandHide.running

        onPageRequested: function(id) { root.page = id; root.dockMode = false }
        onSettingsRequested: {
            root.islandState = "collapsed"
            Plasmoid.internalAction("configure").trigger()
        }
        onInteracted: root.pin()
        onPointerInsideChanged: if (root.hoverOpened) { if (pointerInside) hoverCloseTimer.stop(); else hoverCloseTimer.restart() }
        dockOnly: root.dockMode
        hoverOpened: root.hoverOpened
        onFilesDropped: function (urls) { root.addToShelf(urls) }
        onCloseRequested: root.islandState = "collapsed"

        onVisibleChanged: {
            if (!visible && root.islandState === "expanded") {
                root.islandState = "collapsed"
            }
        }
    }

    // ---- Peek window: alerts only, never takes focus ----
    IslandWindow {
        id: peekWindow
        noFocus: true
        location: islandWindow.location
        media: root.media
        notify: root.notify
        timer: timerState
        wallpaper: root.wallpaper
        page: root.page
        mode: root.islandState === "peek" ? "peek" : "hidden"
        peekItem: peekQueue.current
        visible: root.islandState === "peek" || peekHide.running

        onPeekDismissed: peekQueue.dismiss()
        onPeekAction: function (name) {
            var c = peekQueue.current
            if (c && c.notificationId) root.notify.invokeAction(c.notificationId, name)
            peekQueue.dismiss()
        }

        onPeekClicked: {
            if (peekQueue.current && peekQueue.current.signIn) {   // Proton session ended: clicking signs in
                calendarFeed.signIn()
                peekQueue.dismiss()
                return
            }
            if (peekQueue.current && peekQueue.current.join) {   // meeting alert: clicking joins
                Qt.openUrlExternally(peekQueue.current.join)
                peekQueue.dismiss()
                return
            }
            var p = peekQueue.current ? peekQueue.current.page : root.page
            peekQueue.clear()
            root.page = p
            root.islandState = "expanded"
        }
    }
}
