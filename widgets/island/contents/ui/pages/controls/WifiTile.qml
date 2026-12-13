import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import "../../parts"

ControlTile {
    PlasmaNM.EnabledConnections { id: ec }
    PlasmaNM.Handler { id: handler }
    PlasmaNM.AvailableDevices { id: devices }
    supported: devices.wirelessDeviceAvailable
    icon: on ? "network-wireless-symbolic" : "network-wireless-disconnected-symbolic"
    label: "Wi-Fi"
    on: ec.wirelessEnabled
    detail: !ec.wirelessHwEnabled ? "Switched off on the device" : on ? "On" : "Off"
    onToggled: handler.enableWireless(!ec.wirelessEnabled)
}
