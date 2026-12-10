import QtQuick
import org.kde.taskmanager as TaskManager

// FullscreenWatcher — tracks whether any window is fullscreen via TaskManager.TasksModel
// Exposed via fullscreenActive property; updates on activeTaskChanged and dataChanged signals.

Item {
    id: watcher
    visible: false
    width: 0
    height: 0

    property bool fullscreenActive: false

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    function update() {
        fullscreenActive = tasks.activeTask && tasks.activeTask.valid ? !!tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.IsFullScreen) : false
    }

    Component.onCompleted: watcher.update()

    Connections {
        target: tasks
        ignoreUnknownSignals: true

        function onActiveTaskChanged() {
            watcher.update()
        }

        function onDataChanged() {
            watcher.update()
        }
    }
}
