import QtQuick

// PeekQueue.qml — priority queue that decides what the island peeks and for how long
// Items: { kind, priority, title, detail, icon, ttlMs, page }

Item {
    id: queue
    visible: false
    width: 0
    height: 0

    property bool suppressed: false
    property var current: null
    property var waiting: []
    readonly property bool active: current !== null

    signal shown(var item)
    signal hidden()

    Timer {
        id: ttlTimer
        repeat: false
        onTriggered: queue.dismiss()
    }

    function push(item) {
        if (suppressed && item.priority !== 1) return

        if (current === null) {
            _show(item)
            return
        }

        // Same kind replaces the current alert, except one still waiting for an answer (Allow / Deny).
        if (item.kind === current.kind && !(current.actions && current.actions.length)) {
            _show(item)
            return
        }

        if (item.priority < current.priority) {
            waiting = [current].concat(waiting)
            _show(item)
            return
        }

        waiting = waiting.concat([item])
        waiting.sort(function(a, b) { return a.priority - b.priority })
        if (waiting.length > 3) {
            waiting = waiting.slice(0, 3)
        }
    }

    function _show(item) {
        current = item
        shown(item)
        if (item.ttlMs > 0) {
            ttlTimer.interval = item.ttlMs
            ttlTimer.start()
        } else {
            ttlTimer.stop()
        }
    }

    function dismiss() {
        ttlTimer.stop()
        if (waiting.length > 0) {
            var next = waiting[0]
            waiting = waiting.slice(1)
            _show(next)
        } else {
            current = null
            hidden()
        }
    }

    function clear() {
        ttlTimer.stop()
        waiting = []
        current = null
        hidden()
    }

    onSuppressedChanged: {
        if (suppressed && current !== null && current.priority !== 1) {
            clear()
        }
    }
}
