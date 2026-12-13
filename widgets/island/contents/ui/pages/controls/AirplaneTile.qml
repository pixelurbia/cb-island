import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import "../../parts"

ControlTile {
    PlasmaNM.Handler { id: handler }
    icon: "network-flightmode-on-symbolic"
    label: "Airplane mode"
    on: PlasmaNM.Configuration.airplaneModeEnabled
    detail: on ? "Radios off" : "Off"
    onToggled: {
        var enable = !PlasmaNM.Configuration.airplaneModeEnabled
        handler.enableAirplaneMode(enable)
        PlasmaNM.Configuration.airplaneModeEnabled = enable
    }
}
