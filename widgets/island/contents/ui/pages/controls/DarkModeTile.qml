import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as B
import "../../parts"

ControlTile {
    supported: B.DarkModeControl.otherTheme !== ""
    icon: "lighttable-symbolic"
    label: "Dark mode"
    on: B.DarkModeControl.darkMode
    detail: B.DarkModeControl.currentTheme
    onToggled: B.DarkModeControl.darkMode = !B.DarkModeControl.darkMode
}
