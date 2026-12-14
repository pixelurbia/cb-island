import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.kquickcontrols as KQC

KCMUtils.SimpleKCM {
    id: page
    signal configurationChanged()
    // Changes show on the island as you make them; Apply/OK keeps them, Cancel undoes them.
    LivePreview { id: preview; form: page; keys: ["islandTheme", "islandColor", "textColor", "accentColor", "islandRadius", "pillRadius", "pillAlign", "pillEdgeGap", "pillWidth", "pillHeight", "textSize", "pillTextSize"] }
    function saveConfig() { preview.commit() }
    Component.onDestruction: preview.revert()
    property alias cfg_islandTheme: islandTheme.currentIndex
    readonly property bool themed: islandTheme.currentIndex > 0
    property alias cfg_glassStyle: glassStyle.currentIndex
    property alias cfg_albumTint: albumTint.checked
    property alias cfg_colorfulTabs: colorfulTabs.checked
    property string cfg_islandColor
    property string cfg_textColor
    property string cfg_accentColor
    property alias cfg_islandRadius: islandRadius.value
    property alias cfg_pillRadius: pillRadius.value
    property alias cfg_pillAlign: pillAlign.currentIndex
    property alias cfg_pillEdgeGap: pillEdgeGap.value
    property alias cfg_pillWidth: pillWidth.value
    property alias cfg_textSize: textSize.value
    property alias cfg_pillTextSize: pillTextSize.value
    property alias cfg_pillHeight: pillHeight.value

    // Presets: background, text, accent. "" = the built-in default.
    readonly property var presets: [
        { name: i18n("Default (light)"), c: ["", "", ""] },
        { name: i18n("Dark"), c: ["#1c1c1e", "#f2f2f7", "#0a84ff"] },
        { name: i18n("CB Monitor day"), c: ["#eef0ec", "#121314", "#121314"] },
        { name: i18n("CB Monitor night"), c: ["#16181b", "#e6e8e4", "#e6e8e4"] }
    ]
    function applyPreset(i) {
        cfg_islandColor = presets[i].c[0]; cfg_textColor = presets[i].c[1]; cfg_accentColor = presets[i].c[2]
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: islandTheme
            Kirigami.FormData.label: i18n("Theme:")
            model: [i18n("Your own colours"), i18n("Pearl Frost (light)"), i18n("Dusk Prism (dark)"),
                    i18n("Pearl Frost by day, Dusk Prism by night")]
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: islandTheme.currentIndex === 3
                  ? i18n("Follows your system colours: Dusk Prism while they're dark (for example CB Monitor's night theme), Pearl Frost while they're light.")
                  : page.themed ? i18n("Single-colour tabs, frosted cards and a slowly shifting colour glow around the edge. The colour settings below are used again when you pick \"Your own colours\".")
                  : i18n("Use the colours below.")
        }
        Item { Kirigami.FormData.isSection: true }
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
        QQC2.SpinBox {
            id: islandRadius
            Kirigami.FormData.label: i18n("Island corners:")
            from: 0; to: 60
            textFromValue: function (v) { return v + " px" }
            valueFromText: function (t) { return parseInt(t) || 0 }
        }
        QQC2.SpinBox {
            id: textSize
            Kirigami.FormData.label: i18n("Island text size:")
            from: 70; to: 160; stepSize: 5
            textFromValue: function (v) { return v + "%" }
            valueFromText: function (t) { return parseInt(t) || 100 }
        }
        QQC2.SpinBox {
            id: pillTextSize
            Kirigami.FormData.label: i18n("Pill text size:")
            from: 70; to: 160; stepSize: 5
            textFromValue: function (v) { return v + "%" }
            valueFromText: function (t) { return parseInt(t) || 100 }
        }
        Item { Kirigami.FormData.isSection: true }
        QQC2.ComboBox {
            id: pillAlign
            Kirigami.FormData.label: i18n("Pill position:")
            model: [i18n("Top left"), i18n("Top centre"), i18n("Top right")]
        }
        QQC2.SpinBox {
            id: pillEdgeGap
            Kirigami.FormData.label: i18n("Distance from the edge:")
            enabled: pillAlign.currentIndex !== 1
            from: 0; to: 1200; stepSize: 8
            textFromValue: function (v) { return v + " px" }
            valueFromText: function (t) { return parseInt(t) || 0 }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("The island and its alerts open under the pill wherever it is. With \"Show Plasma notification popups at the top\" on (General), Plasma's own notification popups move to the same side.")
        }
        QQC2.SpinBox {
            id: pillWidth
            Kirigami.FormData.label: i18n("Pill width:")
            from: 40; to: 400; stepSize: 2
            textFromValue: function (v) { return v + " px" }
            valueFromText: function (t) { return parseInt(t) || 118 }
        }
        QQC2.SpinBox {
            id: pillHeight
            Kirigami.FormData.label: i18n("Pill height:")
            from: 20; to: 60
            textFromValue: function (v) { return v + " px" }
            valueFromText: function (t) { return parseInt(t) || 30 }
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Defaults: 118 × 30. The pill still widens to fit a playing track or a timer; the top panel grows to fit a taller pill.")
        }
        QQC2.SpinBox {
            id: pillRadius
            Kirigami.FormData.label: i18n("Pill corners:")
            from: 0; to: 30
            textFromValue: function (v) { return v * 2 >= pillHeight.value ? i18n("Round") : v + " px" }
            valueFromText: function (t) { return parseInt(t) || 30 }
        }
        Item { Kirigami.FormData.isSection: true }
        RowLayout {
            Kirigami.FormData.label: i18n("Colours:")
            enabled: !page.themed
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: page.presets
                QQC2.Button {
                    required property var modelData
                    required property int index
                    text: modelData.name
                    onClicked: page.applyPreset(index)
                }
            }
        }
        KQC.ColorButton {
            Kirigami.FormData.label: i18n("Background:")
            enabled: !page.themed
            color: page.cfg_islandColor || "#ffffff"
            onAccepted: function (c) { page.cfg_islandColor = c.toString() }
        }
        KQC.ColorButton {
            Kirigami.FormData.label: i18n("Text:")
            enabled: !page.themed
            color: page.cfg_textColor || "#1c1c1e"
            onAccepted: function (c) { page.cfg_textColor = c.toString() }
        }
        KQC.ColorButton {
            Kirigami.FormData.label: i18n("Accent:")
            enabled: !page.themed
            color: page.cfg_accentColor || "#1c1c1e"
            onAccepted: function (c) { page.cfg_accentColor = c.toString() }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18n("Accent colours the play and start buttons, and the tabs when they don't each have their own colour. Cards, lines and hints are worked out from the background and text.")
        }
        QQC2.CheckBox {
            id: albumTint
            Kirigami.FormData.label: i18n("Colour:")
            text: i18n("Tint the island with the album art's colour while music plays")
        }
        QQC2.CheckBox {
            id: colorfulTabs
            enabled: !page.themed
            text: i18n("Give each tab its own accent colour")
        }
    }
}
