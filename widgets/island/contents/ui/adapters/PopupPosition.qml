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
    // Plasma's own notification popups go to the top corner (or middle) where the pill is.
    readonly property int target: [NotificationManager.Settings.TopLeft, NotificationManager.Settings.TopCenter,
                                   NotificationManager.Settings.TopRight][Math.max(0, Math.min(2, Plasmoid.configuration.pillAlign))]

    function apply() {
        if (wanted && s.popupPosition !== target) {
            if (Plasmoid.configuration.savedPopupPosition < 0) {
                Plasmoid.configuration.savedPopupPosition = s.popupPosition
            }
            s.popupPosition = target
            s.save()
        } else if (!wanted && Plasmoid.configuration.savedPopupPosition >= 0) {
            s.popupPosition = Plasmoid.configuration.savedPopupPosition
            s.save()
            Plasmoid.configuration.savedPopupPosition = -1
        }
    }

    Component.onCompleted: apply()
    onWantedChanged: apply()
    onTargetChanged: apply()
}
