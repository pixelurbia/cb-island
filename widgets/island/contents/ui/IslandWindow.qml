import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "pages"
import "parts"
import "theme"
import "js/tabs.js" as Tabs

// IslandWindow: the popup under the pill. It holds one IslandShape that is either an
// alert ("peek") or the expanded island with tabs. Mouse wheel anywhere on the island
// (except over a list that can scroll) moves between tabs, one tab per wheel notch.

PlasmaCore.Dialog {
    id: win

    // noFocus: this window only shows alerts ("peeks"). It is a notification-type window that
    // can never take keyboard focus, so a popping alert never steals focus from what you're doing.
    // The opened island is a separate window and does take focus (you clicked it; it has text fields).
    property bool noFocus: false

    backgroundHints: PlasmaCore.Dialog.NoBackground
    type: noFocus ? PlasmaCore.Dialog.Notification : PlasmaCore.Dialog.PopupMenu
    flags: noFocus ? (Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus) : Qt.WindowStaysOnTopHint
    // Close when you click elsewhere, but not in the first moments after opening: on Wayland the
    // window can report "inactive" while it is still being shown, which closed it instantly.
    hideOnWindowDeactivate: false
    property double openedAt: 0
    onVisibleChanged: if (visible) {
        openedAt = Date.now()
        // Keyboard for Ask / Reminders. Not when it opened by hovering: that would steal focus from your app.
        if (!noFocus && !hoverOpened) Qt.callLater(function () { win.requestActivate() })
    }
    onActiveChanged: {
        if (!active && !noFocus && mode === "expanded" && Date.now() - openedAt > 600)
            closeRequested()
    }

    // ---- inputs ----
    property var media: null
    property var notify: null
    property var timer: null
    property var lyrics: null
    property var volume: null
    property var todo: null
    property var stats: null
    property var calendar: null
    property var usage: null
    property var assistant: null
    property string wallpaper: ""

    // Album colours for the wash (Isle tints the island with the cover's hue); artColors lives in mainItem.
    readonly property bool tintWanted: Plasmoid.configuration.albumTint && media !== null && media.playing
                                       && media.hasPlayer && String(media.artUrl).length > 0
    readonly property color tint: tintWanted && artColors.ready ? artColors.dominant : "transparent"
    property string mode: "hidden"          // hidden | peek | expanded
    property var peekItem: null             // { kind, title, detail, icon, art, accent, value, status, page }
    property string page: "media"
    readonly property var peekActions: peekItem && peekItem.actions ? peekItem.actions : []

    signal pageRequested(string id)
    signal peekClicked()
    signal peekDismissed()
    signal peekAction(string name)          // one of an alert's buttons (a notification's actions)
    signal closeRequested()
    signal settingsRequested()
    signal filesDropped(var urls)
    signal interacted()                    // a click anywhere inside (keeps a hover-opened island open)

    // ---- hover to open (Settings → General) ----
    property bool dockOnly: false           // just the row of tabs (the "tab dock"); picking one opens it fully
    property bool hoverOpened: false        // opened by hovering: don't take keyboard focus until clicked
    readonly property bool pointerInside: insideHover.hovered

    // ---- tabs ----
    readonly property bool lyricsOn: lyrics !== null && Plasmoid.configuration.lyricsEnabled
    readonly property var tabs: {
        var t = [
            { id: "search", icon: "search-symbolic", label: "Search", accent: Look.indigo },
            { id: "media", icon: "emblem-music-symbolic", label: "Music", accent: Look.pink },
            { id: "notifications", icon: "notifications-symbolic", label: "Notifications", accent: Look.blue,
              badge: notify !== null && notify.count > 0 && !notify.dnd },
            { id: "focus", icon: "chronometer-symbolic", label: "Focus", accent: Look.green },
            { id: "todo", icon: "checkbox-symbolic", label: "Reminders", accent: Look.orange },
            { id: "calendar", icon: "view-calendar-symbolic", label: "Calendar", accent: Look.red },
            { id: "weather", icon: "weather-few-clouds-symbolic", label: "Weather", accent: Look.teal },
            { id: "system", icon: "speedometer-symbolic", label: "System", accent: Look.indigo },
            { id: "controls", icon: "configure-symbolic", label: "Controls", accent: Look.blue },
            { id: "clipboard", icon: "edit-paste-symbolic", label: "Clipboard", accent: Look.teal },
            { id: "shelf", icon: "folder-download-symbolic", label: "Shelf", accent: Look.orange,
              badge: Plasmoid.configuration.shelfItems.length > 2 }
        ]
        if (assistant !== null) t.push({ id: "ask", icon: "dialog-messages-symbolic", label: "Ask", accent: Look.purple })
        if (usage !== null && usage.wanted) t.push({ id: "usage", icon: "office-chart-bar-symbolic", label: "AI Usage", accent: Look.teal })
        if (lyricsOn) t.splice(1, 0, { id: "lyrics", icon: "view-media-lyrics", label: "Lyrics", accent: Look.purple })
        // Your order and hidden tabs (Settings → Tabs).
        return Tabs.arrange(t, Plasmoid.configuration.tabOrder, Plasmoid.configuration.hiddenTabs)
    }
    // The open page was hidden or isn't available: go to the first tab.
    onTabsChanged: if (mode === "expanded" && !hasTab(page) && tabs.length) pageRequested(tabs[0].id)
    function hasTab(id) {
        for (var i = 0; i < tabs.length; i++) if (tabs[i].id === id) return true
        return false
    }

    // ---- height: each tab remembers its own (drag the handle at the bottom; Settings → Tabs resets) ----
    readonly property var tabHeights: Tabs.parseHeights(Plasmoid.configuration.tabHeights)
    property real dragHeight: -1            // live height while the handle is dragged; saved on release
    function heightFor(id) {
        var h = tabHeights[id]
        if (h === undefined && id === "ask") h = Plasmoid.configuration.askHeight   // older setting
        return Math.max(Tabs.MIN_HEIGHT, h || Tabs.defaultHeight(id))
    }
    function saveHeight(id, h) {
        var m = Tabs.parseHeights(Plasmoid.configuration.tabHeights)
        if (h === null) delete m[id]; else m[id] = Math.round(h)
        Plasmoid.configuration.tabHeights = JSON.stringify(m)
    }
    function tabIndex(id) {
        for (var i = 0; i < tabs.length; i++) if (tabs[i].id === id) return i
        return 0
    }
    function step(delta) {
        var i = (tabIndex(page) + delta + tabs.length) % tabs.length
        pageRequested(tabs[i].id)
    }

    mainItem: Item {
        id: content
        // Sized for the current state plus room for the shadow, so the see-through part of the
        // window stays small and doesn't block clicks. (Keeps its size while hiding.)
        property string frameMode: "peek"
        width: (frameMode === "expanded" ? shape.fullWidth : shape.peekWidth) + 48
        // Grows at once, shrinks with the body so the spring isn't cut off.
        height: (frameMode === "expanded" ? Math.max(shape.fullHeight, shape.bodyHeight) : shape.peekHeight) + (shape.notch ? 32 : 40)
        Connections {
            target: win
            function onModeChanged() { if (win.mode !== "hidden") content.frameMode = win.mode }
        }
        Component.onCompleted: if (win.mode !== "hidden") content.frameMode = win.mode
        focus: true

        HoverHandler { id: insideHover }
        // Notices any click inside (and lets it through) so a hover-opened island stays open once used.
        MouseArea {
            anchors.fill: parent
            z: 1000
            acceptedButtons: Qt.AllButtons
            hoverEnabled: false
            onPressed: function (m) { win.interacted(); m.accepted = false }
        }

        // Album colour, worked out on the main thread. (Kirigami.ImageColors crashed plasmashell when an
        // island was created while music played: its background job outlived the widget.)
        Canvas {
            id: artColors
            visible: false
            width: 12; height: 12
            renderStrategy: Canvas.Immediate
            property url art: win.tintWanted ? win.media.artUrl : ""
            property bool ready: false
            property color dominant: "transparent"
            onArtChanged: {
                ready = false
                if (String(art).length) { if (isImageLoaded(art)) requestPaint(); else loadImage(art) }
            }
            onImageLoaded: requestPaint()
            onPaint: {
                if (!String(art).length || !isImageLoaded(art)) return
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.drawImage(art, 0, 0, width, height)
                var d = ctx.getImageData(0, 0, width, height).data
                // Average, weighted towards colourful pixels so grey borders don't wash the hue out.
                var r = 0, g = 0, b = 0, wsum = 0
                for (var i = 0; i < d.length; i += 4) {
                    var mx = Math.max(d[i], d[i + 1], d[i + 2]), mn = Math.min(d[i], d[i + 1], d[i + 2])
                    var wgt = 0.15 + (mx - mn) / 255
                    r += d[i] * wgt; g += d[i + 1] * wgt; b += d[i + 2] * wgt; wsum += wgt
                }
                if (wsum > 0) { dominant = Qt.rgba(r / wsum / 255, g / wsum / 255, b / wsum / 255, 1); ready = true }
                unloadImage(art)
            }
        }

        Keys.onEscapePressed: win.closeRequested()
        Keys.onLeftPressed: win.step(-1)
        Keys.onRightPressed: win.step(1)
        Keys.onPressed: function(event) {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Tab) { win.step(1); event.accepted = true }
            else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Backtab) { win.step(-1); event.accepted = true }
            else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                var i = event.key - Qt.Key_1
                if (i < win.tabs.length) win.pageRequested(win.tabs[i].id)
                event.accepted = true
            }
        }

        // Wheel: one tab per notch (120 units), at most one change every 200 ms. Off unless
        // Settings → General → "Mouse wheel changes tabs" is on.
        property real wheelAcc: 0
        property double lastWheel: 0
        function wheel(dy) {
            if (win.mode !== "expanded" || !Plasmoid.configuration.wheelTabs) return
            wheelAcc += dy
            if (Math.abs(wheelAcc) < 120 || Date.now() - lastWheel < 200) return
            win.step(wheelAcc > 0 ? -1 : 1)
            wheelAcc = 0
            lastWheel = Date.now()
        }

        // Files dropped anywhere on the open island go on the Shelf.
        DropArea {
            anchors.fill: parent
            onDropped: function (drop) {
                if (drop.hasUrls && drop.urls.length) { win.filesDropped(drop.urls); drop.accept(Qt.CopyAction) }
            }
        }

        IslandShape {
            id: shape
            anchors.fill: parent
            // Notch: the island hangs straight from the top edge (no gap), as if it grows out of the notch.
            // The liquid-glass themes keep it floating, rounded all round: their lit edge would be cut off.
            notch: Plasmoid.configuration.pillStyle === 1 && win.location === PlasmaCore.Types.TopEdge && !Look.liquid
            anchors.topMargin: notch ? 0 : 8
            mode: win.mode
            // Each tab's own height (drag the handle at the bottom; remembered in the settings).
            fullHeight: win.dockOnly ? 46 : win.dragHeight > 0 ? win.dragHeight : win.heightFor(win.page) + (Look.halo ? 16 : 0)
            instant: win.dragHeight > 0
            pillWidth: Math.max(40, Plasmoid.configuration.pillWidth)
            pillHeight: Math.max(20, Plasmoid.configuration.pillHeight)
            glassStyle: Look.liquid ? 1 : Plasmoid.configuration.glassStyle
            peekWidth: win.peekActions.length ? 600 : 380
            // Your width, but never so narrow that the tabs run into the clock (the open tab's name grows).
            fullWidth: Math.max(520, Plasmoid.configuration.islandWidth, tabBar.width + statusRow.width + 56)
            wallpaper: win.wallpaper
            tint: win.tint

            // Wheel catcher behind everything: anything that doesn't take the wheel itself
            // (lists that can scroll do) passes it down to here.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: function(wheel) {
                    content.wheel(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : -wheel.angleDelta.x)
                    wheel.accepted = true
                }
            }

            // ================= PEEK (alert) =================
            Item {
                anchors.fill: parent
                visible: win.mode === "peek"

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(m) { m.button === Qt.RightButton ? win.peekDismissed() : win.peekClicked() }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 16
                    spacing: 10

                    // Badge: cover art, or an icon on a tinted circle.
                    Item {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: win.peekItem && win.peekItem.accent ? win.peekItem.accent : Look.surface1
                            visible: !peekArt.visible
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 18; height: 18
                            visible: !peekArt.visible
                            source: win.peekItem ? win.peekItem.icon : ""
                            isMask: !!(win.peekItem && win.peekItem.kind !== "notification")
                            color: win.peekItem && (win.peekItem.statusAccent || win.peekItem.accent) ? Look.inverse : Look.text
                        }
                        Rectangle {
                            id: peekArt
                            anchors.fill: parent
                            radius: 9
                            clip: true
                            color: Look.surface2
                            visible: !!(win.peekItem && win.peekItem.art) && artImg.status === Image.Ready
                            Image {
                                id: artImg
                                anchors.fill: parent
                                source: win.peekItem && win.peekItem.art ? win.peekItem.art : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: win.peekItem ? win.peekItem.title : ""
                            textFormat: Text.PlainText
                            font.pixelSize: Look.fs(14); font.weight: Font.DemiBold
                            color: Look.text
                            elide: Text.ElideRight; maximumLineCount: 1
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: win.peekItem && win.peekItem.detail ? win.peekItem.detail : ""
                            textFormat: Text.PlainText
                            font.pixelSize: Look.fs(12)
                            color: Look.text2
                            elide: Text.ElideRight; maximumLineCount: 1
                        }
                    }

                    // Right side: a level (volume) or a status pill (Caps Lock "On").
                    LevelBar {
                        visible: !!(win.peekItem && win.peekItem.value !== undefined)
                        Layout.preferredWidth: 84
                        value: win.peekItem && win.peekItem.value !== undefined ? win.peekItem.value : 0
                        fill: win.peekItem && win.peekItem.accent ? win.peekItem.accent : Look.text
                    }
                    Text {
                        visible: !!(win.peekItem && win.peekItem.value !== undefined)
                        text: win.peekItem && win.peekItem.value !== undefined ? Math.round(win.peekItem.value * 100) + "%" : ""
                        font.pixelSize: Look.fs(14); font.weight: Font.DemiBold; font.features: Look.tnum
                        color: Look.text
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                    }
                    // A notification's buttons (Allow / Deny…), the first one filled.
                    Row {
                        visible: win.peekActions.length > 0
                        spacing: 6
                        Repeater {
                            model: win.peekActions.slice(0, 3)
                            PillButton {
                                required property var modelData
                                required property int index
                                text: modelData.label
                                primary: index === 0
                                onClicked: win.peekAction(modelData.name)
                            }
                        }
                    }
                    Rectangle {
                        visible: !!(win.peekItem && win.peekItem.status)
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: statusText.implicitWidth + 20
                        radius: height / 2
                        color: win.peekItem && (win.peekItem.statusAccent || win.peekItem.accent) ? (win.peekItem.statusAccent || win.peekItem.accent) : Look.surface2
                        Text {
                            id: statusText
                            anchors.centerIn: parent
                            text: win.peekItem && win.peekItem.status ? win.peekItem.status : ""
                            font.pixelSize: Look.fs(12); font.weight: Font.DemiBold
                            color: win.peekItem && (win.peekItem.statusAccent || win.peekItem.accent) ? Look.inverse : Look.text
                        }
                    }
                }
            }

            // ================= EXPANDED =================
            Item {
                anchors.fill: parent
                visible: win.mode === "expanded"

                // Header: tabs on the left, live status on the right.
                Item {
                    id: header
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.leftMargin: 14; anchors.rightMargin: 16; anchors.topMargin: 8
                    height: 30

                    TabBar {
                        id: tabBar
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        model: win.tabs
                        current: win.page
                        colorful: Plasmoid.configuration.colorfulTabs && !Look.mono
                        onPicked: function(id) { win.pageRequested(id) }
                    }

                    Row {
                        id: statusRow
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        MusicBars {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: win.media !== null && win.media.playing
                            playing: visible
                            barHeight: 12
                        }
                        Row {   // running timer: mini ring + time left
                            visible: win.timer !== null && (win.timer.running || win.timer.remainingMs > 0)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Ring {
                                width: 14; height: 14; lineWidth: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                value: win.timer && win.timer.durationMs > 0 ? win.timer.remainingMs / win.timer.durationMs : 0
                                color: win.timer && win.timer.phase === "break" ? Look.green : Look.text
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: {
                                    if (!win.timer) return ""
                                    var s = Math.ceil(win.timer.remainingMs / 1000)
                                    return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2)
                                }
                                font.pixelSize: Look.fs(13); font.weight: Font.Normal; font.features: Look.tnum
                                color: Look.text
                            }
                        }
                        Kirigami.Icon {   // Do Not Disturb
                            visible: win.notify !== null && win.notify.dnd
                            width: 14; height: 14
                            anchors.verticalCenter: parent.verticalCenter
                            source: "notifications-disabled-symbolic"; isMask: true
                            color: Look.indigo
                        }
                        Text {
                            id: headerClock
                            anchors.verticalCenter: parent.verticalCenter
                            property date now: new Date()
                            text: Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat))
                            font.pixelSize: Look.fs(13); font.weight: Font.Normal; font.features: Look.tnum
                            color: Look.text
                            Timer {
                                interval: 10000; repeat: true
                                running: win.mode === "expanded"
                                triggeredOnStart: true
                                onTriggered: headerClock.now = new Date()
                            }
                        }
                        Rectangle {   // Halo Glass: a small status light by the clock
                            visible: Look.halo
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6; height: 6; radius: 3
                            color: win.media !== null && win.media.playing ? "#ff9ec4" : "#9fd2ff"
                        }
                        IconButton {   // the widget's settings
                            anchors.verticalCenter: parent.verticalCenter
                            size: 24; iconSize: 14
                            icon: "configure-symbolic"
                            tip: "CB Island settings"
                            onClicked: win.settingsRequested()
                        }
                    }
                }

                // Themes draw a hairline under the header, edge to edge (not the glass themes).
                Rectangle {
                    visible: Look.mono && !Look.liquid && !win.dockOnly
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.top: header.bottom; anchors.topMargin: 5
                    height: 1
                    color: Look.alpha(Look.text, Look.light ? 0.08 : 0.10)
                }

                // Halo Glass: the page sits in a recessed well, darker than the glass, with a lit lower lip.
                Rectangle {
                    visible: Look.halo && !win.dockOnly
                    anchors.top: header.bottom; anchors.topMargin: 6
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.leftMargin: 9; anchors.rightMargin: 9; anchors.bottomMargin: 15
                    radius: Math.max(8, Look.radiusIsland - 10)
                    color: Qt.rgba(0.02, 0.04, 0.10, 0.30)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)
                    Rectangle {   // inner shadow along the top edge
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 1
                        height: 10
                        radius: parent.radius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.22) }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
                        }
                    }
                    Rectangle {   // lit lower lip
                        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 2 * parent.radius; height: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                            GradientStop { position: 0.5; color: Qt.rgba(0.85, 0.92, 1, 0.22) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                        }
                    }
                }

                // Page area, with Isle's sideways slide + fade on tab change.
                Item {
                    id: pageArea
                    visible: !win.dockOnly
                    anchors.top: header.bottom; anchors.topMargin: Look.halo ? 16 : Look.mono ? 14 : 8
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.leftMargin: Look.halo ? 22 : 20; anchors.rightMargin: Look.halo ? 22 : 20
                    anchors.bottomMargin: Look.halo ? 24 : 18
                    clip: true

                    property int lastIndex: 0
                    property int dir: 1

                    Loader {
                        id: pageLoader
                        width: pageArea.width
                        height: pageArea.height
                        active: win.mode === "expanded" && !win.dockOnly
                        sourceComponent: {
                            switch (win.page) {
                            case "media": return win.media !== null ? mediaPage : unavailable
                            case "lyrics": return win.lyrics !== null && win.media !== null ? lyricsPage : unavailable
                            case "notifications": return win.notify !== null ? notifPage : unavailable
                            case "focus": return win.timer !== null ? focusPage : unavailable
                            case "todo": return todoPage
                            case "calendar": return calendarPage
                            case "weather": return weatherPage
                            case "system": return win.stats !== null ? systemPage : unavailable
                            case "controls": return controlsPage
                            case "clipboard": return clipboardPage
                            case "shelf": return shelfPage
                            case "search": return searchPage
                            case "usage": return win.usage !== null ? usagePage : unavailable
                            case "ask": return win.assistant !== null ? askPage : unavailable
                            }
                            return unavailable
                        }
                        onLoaded: slideIn.restart()
                    }
                    ParallelAnimation {
                        id: slideIn
                        NumberAnimation { target: pageLoader; property: "x"; from: 48 * pageArea.dir; to: 0; duration: Look.pageSlide; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: Look.pageSlide; easing.type: Easing.OutCubic }
                    }
                    Connections {
                        target: win
                        function onPageChanged() {
                            var i = win.tabIndex(win.page)
                            pageArea.dir = i >= pageArea.lastIndex ? 1 : -1
                            pageArea.lastIndex = i
                        }
                    }
                }

                // Drag handle: makes this tab taller or shorter (saved per tab when you let go).
                Item {
                    id: grip
                    visible: !win.dockOnly
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    width: 80; height: 14
                    Rectangle {
                        anchors.centerIn: parent
                        width: 36; height: 4; radius: 2
                        color: gripArea.containsMouse || gripArea.pressed ? Look.text2 : Look.text3
                        opacity: gripArea.containsMouse || gripArea.pressed ? 0.9 : 0.45
                    }
                    MouseArea {
                        id: gripArea
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.SizeVerCursor
                        preventStealing: true
                        property real startY: 0
                        property real startH: 0
                        onPressed: function (m) {
                            startY = mapToGlobal(m.x, m.y).y
                            startH = win.heightFor(win.page)
                            win.dragHeight = startH
                        }
                        onPositionChanged: function (m) {
                            if (!pressed) return
                            var maxH = Math.max(300, (Screen.desktopAvailableHeight || 1000) - 140)
                            var h = Math.round(startH + mapToGlobal(m.x, m.y).y - startY)
                            win.dragHeight = Math.max(Tabs.MIN_HEIGHT, Math.min(maxH, h))
                        }
                        onReleased: { win.saveHeight(win.page, win.dragHeight - (Look.halo ? 16 : 0)); win.dragHeight = -1 }
                        onCanceled: win.dragHeight = -1
                        onDoubleClicked: win.saveHeight(win.page, null)
                    }
                }
            }
        }

        // ---- pages ----
        Component { id: mediaPage; MediaPage { media: win.media; volume: win.volume } }
        Component { id: lyricsPage; LyricsPage { lyrics: win.lyrics; media: win.media } }
        Component { id: notifPage; NotificationsPage { notify: win.notify } }
        Component { id: focusPage; TimerPage { timer: win.timer } }
        Component { id: todoPage; TodoPage { todo: win.todo; timer: win.timer } }
        Component { id: calendarPage; CalendarPage { feed: win.calendar } }
        Component { id: usagePage; UsagePage { usage: win.usage } }
        Component { id: askPage; AskPage { assistant: win.assistant; island: shape } }
        Component { id: systemPage; SystemPage { stats: win.stats } }
        Component { id: weatherPage; WeatherPage {} }
        Component { id: controlsPage; ControlsPage {} }
        // Clipboard needs Plasma's clipboard module; if it's missing the tab says so.
        Component { id: clipboardPage; Loader {
            source: "pages/ClipboardPage.qml"
            Text {
                anchors.centerIn: parent
                visible: parent.status === Loader.Error
                text: "Plasma's clipboard (Klipper) isn't available"
                color: Look.text3; font.pixelSize: Look.fs(12)
            }
        } }
        Component { id: shelfPage; ShelfPage {} }
        // Search needs Plasma's KRunner module (milou); if it's missing the tab says so.
        Component { id: searchPage; Loader {
            source: "pages/SearchPage.qml"
            Connections { target: parent.item; ignoreUnknownSignals: true; function onDone() { win.closeRequested() } }
            Text {
                anchors.centerIn: parent
                visible: parent.status === Loader.Error
                text: "Plasma's search (KRunner) isn't available"
                color: Look.text3; font.pixelSize: Look.fs(12)
            }
        } }
        Component {
            id: unavailable
            Item {
                Text {
                    anchors.centerIn: parent
                    text: "Not available"
                    font.pixelSize: Look.fs(14); font.weight: Font.Medium
                    color: Look.text3
                }
            }
        }
    }
}
