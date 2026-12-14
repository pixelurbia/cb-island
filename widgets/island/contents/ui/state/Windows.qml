pragma Singleton
import QtQuick
import org.kde.taskmanager as TaskManager

// Windows: "minimize all" for the Controls tab, like Plasma's Minimize All widget.
// minimizeAll() minimizes every window on the current desktop and activity (all screens) and
// remembers them; restore() brings back the same ones. Activating a window yourself in between
// forgets the list, so the next press minimizes again. A singleton, so the list survives the
// island closing (it usually does, since the windows behind it go away).
QtObject {
    id: w
    property bool minimized: false
    property var ids: []          // WinIdList of each window we minimized
    property bool busy: false     // our own minimizing changes the active window: don't count that

    readonly property TaskManager.VirtualDesktopInfo desktops: TaskManager.VirtualDesktopInfo {}
    readonly property TaskManager.ActivityInfo activities: TaskManager.ActivityInfo {}
    readonly property TaskManager.TasksModel tasks: TaskManager.TasksModel {
        sortMode: TaskManager.TasksModel.SortDisabled
        groupMode: TaskManager.TasksModel.GroupDisabled
        virtualDesktop: w.desktops.currentDesktop
        activity: w.activities.currentActivity
        filterByVirtualDesktop: true
        filterByActivity: true
        onActiveTaskChanged: if (w.minimized && !w.busy && w.tasks.activeTask.valid) { w.minimized = false; w.ids = [] }
    }
    readonly property Timer settle: Timer { interval: 400; onTriggered: w.busy = false }

    function role(r) { return TaskManager.AbstractTasksModel[r] }
    function same(a, b) { return a && b && String(a) === String(b) }

    function minimizeAll() {
        busy = true
        var list = []
        for (var i = 0; i < tasks.count; i++) {
            var idx = tasks.makeModelIndex(i)
            if (!tasks.data(idx, role("IsWindow")) || tasks.data(idx, role("IsMinimized"))) continue
            if (!tasks.data(idx, role("IsMinimizable"))) continue
            list.push(tasks.data(idx, role("WinIdList")))
            tasks.requestToggleMinimized(idx)
        }
        ids = list
        minimized = list.length > 0
        settle.restart()
    }
    function restore() {
        busy = true
        for (var i = tasks.count - 1; i >= 0; i--) {
            var idx = tasks.makeModelIndex(i)
            var wid = tasks.data(idx, role("WinIdList"))
            if (!tasks.data(idx, role("IsMinimized"))) continue
            for (var j = 0; j < ids.length; j++)
                if (same(ids[j], wid)) { tasks.requestToggleMinimized(idx); break }
        }
        ids = []
        minimized = false
        settle.restart()
    }
    function toggle() { if (minimized) restore(); else minimizeAll() }
}
