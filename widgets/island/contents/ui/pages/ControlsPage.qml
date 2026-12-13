import QtQuick
import QtQuick.Layouts
import "../theme"

// ControlsPage: quick toggles (Wi-Fi, Bluetooth, airplane mode, microphone, night light, dark mode),
// brightness per monitor, output device and volume, and volume per app.
// Each control loads on its own: one this PC (or distro) doesn't have just isn't shown.
Flickable {
    id: page
    clip: true
    contentWidth: width
    contentHeight: col.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    ColumnLayout {
        id: col
        width: page.width
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 8; columnSpacing: 8
            Repeater {
                model: ["WifiTile.qml", "BluetoothTile.qml", "AirplaneTile.qml",
                        "MicTile.qml", "NightLightTile.qml", "DarkModeTile.qml"]
                delegate: Loader {
                    required property string modelData
                    source: "controls/" + modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    visible: status === Loader.Ready && item.supported
                }
            }
        }

        Repeater {
            model: [{ file: "BrightnessSection.qml", title: "Brightness" }, { file: "AudioSection.qml", title: "Sound" }]
            delegate: ColumnLayout {
                id: section
                required property var modelData
                Layout.fillWidth: true
                spacing: 6
                visible: loader.status === Loader.Ready && loader.item.supported
                Text {
                    text: section.modelData.title
                    color: Look.text2
                    font.pixelSize: Look.fs(11); font.weight: Font.DemiBold
                }
                Loader {
                    id: loader
                    Layout.fillWidth: true
                    source: "controls/" + section.modelData.file
                }
            }
        }
        Item { implicitHeight: 6 }
    }
}
