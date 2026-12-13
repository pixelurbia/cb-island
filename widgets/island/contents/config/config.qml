import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("General")
        icon: "preferences-desktop-theme-global"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: i18n("Tabs")
        icon: "view-list-details"
        source: "configTabs.qml"
    }
    ConfigCategory {
        name: i18n("Appearance")
        icon: "preferences-desktop-color"
        source: "configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Connections")
        icon: "network-connect"
        source: "configConnections.qml"
    }
}
