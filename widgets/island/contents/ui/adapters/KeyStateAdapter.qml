// KeyStateAdapter - monitors Caps Lock state and emits capsToggled signal
import QtQuick
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator

Item {
    id: keys
    visible: false
    width: 0
    height: 0

    property double startedAt: Date.now()
    readonly property bool capsLocked: caps.locked

    signal capsToggled(bool on)

    KeyboardIndicator.KeyState {
        id: caps
        key: Qt.Key_CapsLock
    }

    Connections {
        target: caps

        function onLockedChanged() {
            if (Date.now() - keys.startedAt >= 2000) {
                keys.capsToggled(caps.locked)
            }
        }
    }
}
