// NotifyAdapter — wraps org.kde.notificationmanager Notifications model and Settings
// Provides dnd status, notification count, recent list, and actions (dismiss, invoke, clear).

import QtQuick
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.plasmoid

Item {
    id: adapter
    visible: false
    width: 0
    height: 0

    property double nowTick: Date.now()
    property double startedAt: Date.now()
    // Plasma's own Do Not Disturb.
    readonly property bool plasmaDnd: notifSettings.notificationsInhibitedByApplication
        || (notifSettings.notificationsInhibitedUntil
            && notifSettings.notificationsInhibitedUntil.getTime() > adapter.nowTick)

    // "Island only": Plasma's popups (and their sounds) stay off by keeping Plasma in Do Not
    // Disturb; notifications still arrive in the list the island reads, so the island shows
    // them. The island then has its own Do Not Disturb switch.
    readonly property bool islandOnly: Plasmoid.configuration.islandOnlyNotifications
    readonly property bool dnd: islandOnly ? Plasmoid.configuration.islandDnd : plasmaDnd

    function applyIslandOnly() {
        if (islandOnly) {
            if (!plasmaDnd || notifSettings.criticalPopupsInDoNotDisturbMode) {
                notifSettings.notificationsInhibitedUntil = new Date(Date.now() + 100 * 365 * 24 * 3600 * 1000)
                notifSettings.criticalPopupsInDoNotDisturbMode = false
                notifSettings.save()
                Plasmoid.configuration.plasmaDndByIsland = true
            }
        } else if (Plasmoid.configuration.plasmaDndByIsland) {    // give Plasma its popups back
            notifSettings.notificationsInhibitedUntil = new Date(0)
            notifSettings.criticalPopupsInDoNotDisturbMode = true
            notifSettings.save()
            Plasmoid.configuration.plasmaDndByIsland = false
        }
        adapter.nowTick = Date.now()
    }
    onIslandOnlyChanged: applyIslandOnly()
    // If something (the tray, a shortcut) turns Plasma's DND off again, put it back.
    onPlasmaDndChanged: if (islandOnly && !plasmaDnd) Qt.callLater(applyIslandOnly)
    readonly property int count: notifModel.count
    property var recent: []

    signal newNotification(string appName, string appIcon, string summary, string body,
                           int notificationId, string desktopEntry, var actions)

    // A notification's buttons: [{ name, label }] (Plasma's "default" action, a click on the
    // notification itself, isn't a button).
    function actionsAt(idx) {
        let names = notifModel.data(idx, NotificationManager.Notifications.ActionNamesRole) || []
        let labels = notifModel.data(idx, NotificationManager.Notifications.ActionLabelsRole) || []
        let a = []
        for (let i = 0; i < names.length; i++)
            if (names[i] !== "default" && labels[i]) a.push({ name: names[i], label: labels[i] })
        return a
    }

    NotificationManager.Notifications {
        id: notifModel
        showNotifications: true
        showJobs: false
        showExpired: true
        showDismissed: false
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        limit: 10
    }

    NotificationManager.Settings {
        id: notifSettings
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: adapter.nowTick = Date.now()
    }

    Component.onCompleted: { refresh(); applyIslandOnly() }

    Connections {
        target: notifModel
        ignoreUnknownSignals: true

        function onRowsInserted(parent, first, last) {
            refresh()
            for (let r = first; r <= last; r++) {
                let expired = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.ExpiredRole)
                if (expired) continue
                if (Date.now() - adapter.startedAt < 3000) continue
                let id = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.IdRole)
                let appName = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.ApplicationNameRole)
                let appIcon = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.ApplicationIconNameRole)
                if (!appIcon || appIcon === "") {
                    appIcon = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.IconNameRole)
                }
                if (!appIcon || appIcon === "") {
                    appIcon = "preferences-desktop-notification"
                }
                let summary = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.SummaryRole)
                let body = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.BodyRole)
                let desktopEntry = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.DesktopEntryRole)
                adapter.newNotification(appName, appIcon, summary, body, id, desktopEntry,
                                        adapter.actionsAt(notifModel.index(r, 0)))
            }
        }

        function onRowsRemoved(parent, first, last) {
            refresh()
        }

        function onDataChanged(topLeft, bottomRight, roles) {
            refresh()
        }

        function onModelReset() {
            refresh()
        }
    }

    function refresh() {
        let arr = []
        for (let r = 0; r < notifModel.count; r++) {
            let idx = notifModel.index(r, 0)
            let id = notifModel.data(idx, NotificationManager.Notifications.IdRole)
            let appName = notifModel.data(idx, NotificationManager.Notifications.ApplicationNameRole)
            let appIcon = notifModel.data(idx, NotificationManager.Notifications.ApplicationIconNameRole)
            if (!appIcon || appIcon === "") {
                appIcon = notifModel.data(idx, NotificationManager.Notifications.IconNameRole)
            }
            if (!appIcon || appIcon === "") {
                appIcon = "preferences-desktop-notification"
            }
            let summary = notifModel.data(idx, NotificationManager.Notifications.SummaryRole)
            let body = notifModel.data(idx, NotificationManager.Notifications.BodyRole)
            let desktopEntry = notifModel.data(idx, NotificationManager.Notifications.DesktopEntryRole)
            let created = notifModel.data(idx, NotificationManager.Notifications.CreatedRole)
            let actions = adapter.actionsAt(idx)
            arr.push({ id, appName, appIcon, summary, body, desktopEntry, created, actions })
        }
        adapter.recent = arr
    }

    function rowForId(id) {
        for (let r = 0; r < notifModel.count; r++) {
            let rowId = notifModel.data(notifModel.index(r, 0), NotificationManager.Notifications.IdRole)
            if (rowId === id) return r
        }
        return -1
    }

    function dismiss(id) {
        let row = adapter.rowForId(id)
        if (row >= 0) {
            notifModel.close(notifModel.index(row, 0))
        }
    }

    function has(id) { return adapter.rowForId(id) >= 0 }

    // Press one of a notification's buttons (e.g. Allow / Deny); the notification then closes.
    function invokeAction(id, name) {
        let row = adapter.rowForId(id)
        if (row >= 0) {
            notifModel.invokeAction(notifModel.index(row, 0), name, NotificationManager.Notifications.Close)
        }
    }

    function invokeDefault(id) {
        let row = adapter.rowForId(id)
        if (row >= 0) {
            notifModel.invokeDefaultAction(notifModel.index(row, 0), NotificationManager.Notifications.Close)
        }
    }

    function setDnd(on) {
        if (islandOnly) { Plasmoid.configuration.islandDnd = on; return }
        notifSettings.notificationsInhibitedUntil = on ? new Date(Date.now() + 100 * 365 * 24 * 3600 * 1000) : new Date(0)
        notifSettings.save()
        adapter.nowTick = Date.now()
    }
    function toggleDnd() { setDnd(!adapter.dnd) }

    function clearAll() {
        for (let r = notifModel.count - 1; r >= 0; r--) {
            notifModel.close(notifModel.index(r, 0))
        }
    }
}
