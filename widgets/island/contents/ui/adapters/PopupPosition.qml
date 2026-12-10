import QtQuick
import org.kde.plasma.plasmoid
import org.kde.notificationmanager as NotificationManager

Item {
    id: pp
    visible: false
    width: 0
    height: 0

    NotificationManager.Settings {
        id: s
    }

    readonly property bool wanted: Plasmoid.configuration.movePlasmaPopups

    function apply() {
        if (wanted && s.popupPosition !== NotificationManager.Settings.TopCenter) {
            if (Plasmoid.configuration.savedPopupPosition < 0) {
                Plasmoid.configuration.savedPopupPosition = s.popupPosition
            }
            s.popupPosition = NotificationManager.Settings.TopCenter
            s.save()
        } else if (!wanted && Plasmoid.configuration.savedPopupPosition >= 0) {
            s.popupPosition = Plasmoid.configuration.savedPopupPosition
            s.save()
            Plasmoid.configuration.savedPopupPosition = -1
        }
    }

    Component.onCompleted: apply()
    onWantedChanged: apply()
}
