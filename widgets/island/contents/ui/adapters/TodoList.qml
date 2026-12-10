import QtQuick
import org.kde.plasma.plasmoid

// TodoList: Isle's Reminders checklist. Items are saved in the widget config as JSON.
Item {
    id: todo
    visible: false; width: 0; height: 0

    property var items: []                  // [{ title, done }]
    readonly property int openCount: items.filter(function (i) { return !i.done }).length

    function save() { Plasmoid.configuration.todos = JSON.stringify(items) }
    function change(fn) { var copy = items.slice(); fn(copy); items = copy; save() }

    function add(title) {
        var t = (title || "").trim()
        if (!t.length || items.length >= 30) return
        change(function (a) { a.push({ title: t, done: false }) })
    }
    function toggle(i) { change(function (a) { a[i] = { title: a[i].title, done: !a[i].done } }) }
    function remove(i) { change(function (a) { a.splice(i, 1) }) }
    function clearDone() { change(function (a) { for (var i = a.length - 1; i >= 0; i--) if (a[i].done) a.splice(i, 1) }) }

    Component.onCompleted: {
        try {
            var parsed = JSON.parse(Plasmoid.configuration.todos || "[]")
            items = Array.isArray(parsed) ? parsed : []
        } catch (e) { items = [] }
    }
}
