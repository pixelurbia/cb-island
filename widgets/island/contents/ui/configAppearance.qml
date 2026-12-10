import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

KCMUtils.SimpleKCM {
    property alias cfg_glassStyle: glassStyle.currentIndex
    property alias cfg_albumTint: albumTint.checked
    property alias cfg_colorfulTabs: colorfulTabs.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: glassStyle
            Kirigami.FormData.label: i18n("Island look:")
            model: [i18n("Solid white"), i18n("Frosted glass"), i18n("Clear glass")]
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Glass shows your desktop wallpaper, blurred, behind the island. Plasma doesn't let widgets blur the windows underneath, so over a window you still see the frosted wallpaper.")
        }
        QQC2.CheckBox {
            id: albumTint
            Kirigami.FormData.label: i18n("Colour:")
            text: i18n("Tint the island with the album art's colour while music plays")
        }
        QQC2.CheckBox {
            id: colorfulTabs
            text: i18n("Give each tab its own accent colour")
        }
    }
}
