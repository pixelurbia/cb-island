import QtQuick
import org.kde.bluezqt as BluezQt
import "../../parts"

ControlTile {
    readonly property var mgr: BluezQt.Manager
    readonly property int connected: {
        var n = 0, d = mgr.devices
        for (var i = 0; i < d.length; i++) if (d[i].connected) n++
        return n
    }
    supported: mgr.adapters.length > 0
    icon: on ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic"
    label: "Bluetooth"
    on: mgr.bluetoothOperational
    detail: !on ? "Off" : connected > 0 ? connected + " connected" : "On"
    onToggled: {
        // Same as Plasma's Bluetooth applet: unblock/block, then power the adapters.
        var enable = !mgr.bluetoothOperational
        mgr.bluetoothBlocked = !enable
        for (var i = 0; i < mgr.adapters.length; i++) mgr.adapters[i].powered = enable
    }
}
