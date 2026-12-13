import QtQuick
import QtQuick.Layouts
import "../parts"
import "../theme"

// TimerPage (Focus): ring with time and phase, Start/Pause and reset, Work/Break steppers, quick timers.
Item {
    id: page
    required property var timer

    readonly property bool onBreak: timer.phase === "break"
    readonly property bool hasTime: timer.remainingMs > 0
    function mmss(ms) {
        var s = Math.ceil(ms / 1000)
        return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 28

        // Ring: dark while focusing, green on a break.
        Item {
            Layout.preferredWidth: 120; Layout.preferredHeight: 120
            Layout.alignment: Qt.AlignVCenter
            Ring {
                anchors.fill: parent
                lineWidth: 7
                color: page.onBreak ? Look.green : Look.text
                value: page.timer.durationMs > 0 ? page.timer.remainingMs / page.timer.durationMs : 0
            }
            Column {
                anchors.centerIn: parent
                spacing: 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.hasTime ? page.mmss(page.timer.remainingMs) : page.timer.workMin + ":00"
                    font.pixelSize: Look.fs(24); font.weight: Font.Light; font.features: Look.tnum
                    font.letterSpacing: -0.5
                    color: Look.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.timer.phase === "focus" ? "Focus" : page.onBreak ? "Break" : page.hasTime ? "Timer" : "Ready"
                    font.pixelSize: Look.fs(12); font.weight: Font.Medium
                    color: page.onBreak ? Look.green : Look.text2
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 14

            // Start / Pause / Resume + reset.
            RowLayout {
                spacing: 8
                PillButton {
                    pillHeight: 34; pixelSize: 14
                    primary: true
                    accent: page.onBreak ? Look.green : Look.dark
                    icon: page.timer.running ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                    text: page.timer.running ? "Pause" : page.hasTime ? "Resume" : "Start Focus"
                    onClicked: {
                        if (page.timer.running) page.timer.pause()
                        else if (page.hasTime) page.timer.resume()
                        else page.timer.startFocus()
                    }
                }
                IconButton {
                    size: 34
                    icon: "view-refresh-symbolic"
                    visible: page.hasTime
                    onClicked: page.timer.reset()
                }
            }

            // Work / Break steppers in pills.
            RowLayout {
                spacing: 8
                Repeater {
                    model: [
                        { label: "Work", value: page.timer.workMin, set: function (v) { page.timer.setWork(v) } },
                        { label: "Break", value: page.timer.breakMin, set: function (v) { page.timer.setBreak(v) } }
                    ]
                    Rectangle {
                        id: stepper
                        required property var modelData
                        height: 30
                        width: stepRow.implicitWidth + 16
                        radius: height / 2
                        color: Look.surface1
                        border.width: Look.glass ? 1 : 0
                        border.color: Look.paneEdge
                        Row {
                            id: stepRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: stepper.modelData.label
                                font.pixelSize: Look.fs(12); font.weight: Font.Medium
                                color: Look.text2
                                rightPadding: 4
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: stepper.modelData.value
                                font.pixelSize: Look.fs(13); font.weight: Font.Normal; font.features: Look.tnum
                                color: Look.text
                                width: 20; horizontalAlignment: Text.AlignHCenter
                            }
                            Repeater {
                                model: [-1, 1]
                                Rectangle {
                                    required property int modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22; height: 22; radius: 11
                                    color: stepArea.pressed ? Look.press : stepArea.containsMouse ? Look.hover : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.modelData < 0 ? "−" : "+"
                                        font.pixelSize: Look.fs(15); font.weight: Font.Medium
                                        color: Look.text
                                    }
                                    MouseArea {
                                        id: stepArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var v = stepper.modelData.value, d = parent.modelData
                                            stepper.modelData.set(v + d * ((d > 0 ? v >= 10 : v > 10) ? 5 : 1))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Quick plain timers.
            RowLayout {
                spacing: 6
                Text {
                    text: "Quick"
                    font.pixelSize: Look.fs(12); font.weight: Font.Medium
                    color: Look.text3
                    rightPadding: 2
                }
                Repeater {
                    model: [1, 5, 10, 15]
                    PillButton {
                        required property int modelData
                        text: modelData + " min"
                        onClicked: { page.timer.reset(); page.timer.start(modelData * 60000) }
                    }
                }
            }
        }
    }
}
