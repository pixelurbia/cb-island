import QtQuick
import "../../parts"
import "../../state"

// Minimize all: every window on this desktop goes down; press again to bring the same ones back.
ControlTile {
    icon: "window-minimize-symbolic"
    label: "Minimize all"
    on: Windows.minimized
    detail: on ? "Press to bring back" : "Clear the desktop"
    onToggled: Windows.toggle()
}
