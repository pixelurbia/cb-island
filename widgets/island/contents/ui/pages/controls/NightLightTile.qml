import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as B
import "../../parts"

ControlTile {
    icon: "redshift-status-on"
    label: "Night Light"
    on: !B.NightLightInhibitor.inhibited
    detail: on ? "Follows its schedule" : "Paused"
    onToggled: B.NightLightInhibitor.toggleInhibition()
}
