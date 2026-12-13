import QtQuick
import org.kde.plasma.private.volume as Vol
import "../../parts"

ControlTile {
    readonly property var source: Vol.PreferredDevice.source
    supported: source !== null && source !== undefined
    icon: on ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic"
    label: "Microphone"
    on: supported && source.muted          // "on" = muted, so the tile lights up when the mic is off
    detail: on ? "Muted" : supported ? source.description : ""
    onToggled: if (supported) source.muted = !source.muted
}
