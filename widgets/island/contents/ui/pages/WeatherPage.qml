import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "../adapters"
import "../parts"
import "../theme"

// WeatherPage: now (big), the next hours, and the week. From Open-Meteo (free, no account);
// only the place you typed in Settings → Connections is sent. Refreshed every 15 minutes while open.
Item {
    id: page
    readonly property string place: Plasmoid.configuration.weatherPlace
    readonly property string unit: {
        var u = Plasmoid.configuration.weatherUnits
        if (u === 1) return "c"
        if (u === 2) return "f"
        return Qt.locale().measurementSystem === Locale.ImperialUSSystem ? "f" : "c"
    }
    property var w: null
    property string error: ""
    property bool loading: false

    Helper { id: helper }
    function refresh() {
        if (!place) { w = null; error = ""; return }
        loading = true
        helper.run(["weather", place, unit], function (r) {
            page.loading = false
            if (!r || r.error) { page.error = r && r.error ? r.error : "no answer"; return }
            page.error = ""
            page.w = r
        })
    }
    Component.onCompleted: refresh()
    onPlaceChanged: refresh()
    onUnitChanged: refresh()
    Timer { interval: 15 * 60000; repeat: true; running: page.visible; onTriggered: page.refresh() }

    // WMO weather codes → words and Breeze icons.
    function words(c) {
        if (c === 0) return "Clear"
        if (c === 1) return "Mostly clear"
        if (c === 2) return "Partly cloudy"
        if (c === 3) return "Cloudy"
        if (c === 45 || c === 48) return "Fog"
        if (c >= 51 && c <= 57) return "Drizzle"
        if (c >= 61 && c <= 65) return c === 65 ? "Heavy rain" : "Rain"
        if (c === 66 || c === 67) return "Freezing rain"
        if (c >= 71 && c <= 77) return "Snow"
        if (c >= 80 && c <= 82) return "Showers"
        if (c === 85 || c === 86) return "Snow showers"
        if (c >= 95) return "Thunderstorm"
        return "—"
    }
    function icon(c, day) {
        var n = day === 0
        if (c === 0) return n ? "weather-clear-night" : "weather-clear"
        if (c === 1 || c === 2) return n ? "weather-few-clouds-night" : "weather-few-clouds"
        if (c === 3) return "weather-many-clouds"
        if (c === 45 || c === 48) return "weather-fog"
        if (c >= 51 && c <= 57) return "weather-showers-scattered"
        if (c === 66 || c === 67) return "weather-freezing-rain"
        if ((c >= 61 && c <= 65) || (c >= 80 && c <= 82)) return "weather-showers"
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather-snow"
        if (c >= 95) return "weather-storm"
        return "weather-clouds"
    }
    function hourLabel(t, i) {
        if (i === 0) return "Now"
        var h = parseInt(t.slice(0, 2), 10)
        if (!/a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))) return t     // 24-hour clock
        return (h % 12 || 12) + (h < 12 ? "a" : "p")
    }
    function dayLabel(d, i) {
        if (i === 0) return "Today"
        var dt = new Date(d + "T12:00:00")
        return Qt.locale().dayName(dt.getDay(), Locale.ShortFormat)
    }

    // ---- no place yet / error ----
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 8
        visible: !page.w
        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 34; Layout.preferredHeight: 34
            source: "weather-few-clouds"
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: page.loading ? "Getting the weather…"
                : !page.place ? "Add your town in Settings → Connections"
                : "Couldn't get the weather"
            font.pixelSize: Look.fs(14); font.weight: Font.Medium
            color: Look.text2
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: !page.loading && page.error.length > 0 && !!page.place
            text: page.error
            font.pixelSize: Look.fs(11)
            color: Look.text3
        }
        Text {   // retry
            Layout.alignment: Qt.AlignHCenter
            visible: !page.loading && page.place.length > 0
            text: "Try again"
            font.pixelSize: Look.fs(12); font.weight: Font.DemiBold; font.underline: retryArea.containsMouse
            color: Look.text
            MouseArea { id: retryArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.refresh() }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 16
        visible: !!page.w

        // ---- now ----
        ColumnLayout {
            Layout.preferredWidth: 190
            Layout.fillHeight: true
            spacing: 2
            RowLayout {
                spacing: 10
                Kirigami.Icon {
                    Layout.preferredWidth: 52; Layout.preferredHeight: 52
                    source: page.w ? page.icon(page.w.code, page.w.day) : ""
                    isMask: !Look.light; color: Look.text
                }
                Text {
                    text: page.w ? page.w.temp + "°" : ""
                    font.pixelSize: Look.fs(42); font.weight: Font.Light; font.features: Look.tnum
                    color: Look.text
                }
            }
            Text {
                text: page.w ? page.words(page.w.code) : ""
                font.pixelSize: Look.fs(15); font.weight: Font.DemiBold
                color: Look.text
            }
            Text {
                Layout.fillWidth: true
                text: page.w ? page.w.place : ""
                font.pixelSize: Look.fs(12)
                color: Look.text2
                elide: Text.ElideRight
            }
            Item { Layout.fillHeight: true }
            Text {
                text: page.w && page.w.days.length ? "H " + page.w.days[0].max + "°   L " + page.w.days[0].min + "°" : ""
                font.pixelSize: Look.fs(12); font.weight: Font.Medium; font.features: Look.tnum
                color: Look.text
            }
            Text {
                text: page.w ? "Feels " + page.w.feels + "°  ·  " + page.w.humidity + "%  ·  " + page.w.wind + " " + page.w.windUnit : ""
                font.pixelSize: Look.fs(11); font.features: Look.tnum
                color: Look.text2
            }
        }

        Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Look.hairline }

        // ---- hours, then days ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Row {   // next hours
                id: hoursRow
                Layout.fillWidth: true
                Repeater {
                    model: page.w ? page.w.hours.slice(0, 8) : []
                    Column {
                        required property var modelData
                        required property int index
                        width: hoursRow.width / 8
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: page.hourLabel(modelData.t, index)
                            font.pixelSize: Look.fs(10); font.weight: Font.Medium
                            color: index === 0 ? Look.text : Look.text2
                        }
                        Kirigami.Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 22; height: 22
                            source: page.icon(modelData.code, modelData.day)
                            isMask: !Look.light; color: Look.text
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.temp + "°"
                            font.pixelSize: Look.fs(12); font.weight: Font.DemiBold; font.features: Look.tnum
                            color: Look.text
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.pop >= 20 ? modelData.pop + "%" : " "
                            font.pixelSize: Look.fs(9); font.features: Look.tnum
                            color: Look.liquid ? Look.accentFor("weather") : Look.blue
                        }
                    }
                }
            }

            RowLayout {   // the week
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                Repeater {
                    model: page.w ? page.w.days.slice(0, 6) : []
                    Rectangle {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 64
                        radius: Look.radiusCard
                        color: Look.surface1
                        border.width: Look.panes ? 1 : 0
                        border.color: Look.paneEdge
                        Column {
                            anchors.centerIn: parent
                            spacing: 3
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: page.dayLabel(modelData.date, index)
                                font.pixelSize: Look.fs(11); font.weight: Font.DemiBold
                                color: Look.text
                            }
                            Kirigami.Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 22; height: 22
                                source: page.icon(modelData.code, 1)
                                isMask: !Look.light; color: Look.text
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6
                                Text {
                                    text: modelData.max + "°"
                                    font.pixelSize: Look.fs(11); font.weight: Font.Medium; font.features: Look.tnum
                                    color: Look.text
                                }
                                Text {
                                    text: modelData.min + "°"
                                    font.pixelSize: Look.fs(11); font.weight: Font.Medium; font.features: Look.tnum
                                    color: Look.text3
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
