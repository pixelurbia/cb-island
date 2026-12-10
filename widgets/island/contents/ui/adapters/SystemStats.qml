// SystemStats adapter — wraps KSysGuard sensors to expose CPU, RAM, network and GPU data.
// All sensors are disabled when inactive to keep CPU usage at zero.
import QtQuick
import org.kde.ksysguard.sensors as Sensors

Item {
    id: stats
    visible: false
    width: 0
    height: 0

    property bool active: false

    Sensors.Sensor {
        id: cpuSensor
        sensorId: "cpu/all/usage"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: memPctSensor
        sensorId: "memory/physical/usedPercent"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: memUsedSensor
        sensorId: "memory/physical/used"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: swapPctSensor
        sensorId: "memory/swap/usedPercent"
        updateRateLimit: 2000
        enabled: stats.active
    }
    Sensors.Sensor {
        id: swapUsedSensor
        sensorId: "memory/swap/used"
        updateRateLimit: 2000
        enabled: stats.active
    }
    Sensors.Sensor {
        id: swapTotalSensor
        sensorId: "memory/swap/total"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: memTotalSensor
        sensorId: "memory/physical/total"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: downSensor
        sensorId: "network/all/download"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: upSensor
        sensorId: "network/all/upload"
        updateRateLimit: 2000
        enabled: stats.active
    }

    Sensors.Sensor {
        id: gpuSensor
        sensorId: "gpu/all/usage"
        updateRateLimit: 2000
        enabled: stats.active
    }

    readonly property real cpu: Number.isFinite(cpuSensor.value) ? cpuSensor.value : 0
    readonly property real ram: Number.isFinite(memPctSensor.value) ? memPctSensor.value : 0
    readonly property real ramUsedGiB: Number.isFinite(memUsedSensor.value) ? Number((memUsedSensor.value / 1073741824).toFixed(1)) : 0
    readonly property real swap: Number.isFinite(swapPctSensor.value) ? swapPctSensor.value : 0
    readonly property real swapUsedGiB: Number.isFinite(swapUsedSensor.value) ? Number((swapUsedSensor.value / 1073741824).toFixed(1)) : 0
    readonly property real swapTotalGiB: Number.isFinite(swapTotalSensor.value) ? Number((swapTotalSensor.value / 1073741824).toFixed(1)) : 0
    readonly property bool hasSwap: swapTotalGiB > 0
    readonly property real ramTotalGiB: Number.isFinite(memTotalSensor.value) ? Number((memTotalSensor.value / 1073741824).toFixed(1)) : 0
    readonly property real downKiBs: Number.isFinite(downSensor.value) ? downSensor.value / 1024 : 0
    readonly property real upKiBs: Number.isFinite(upSensor.value) ? upSensor.value / 1024 : 0
    readonly property real gpu: Number.isFinite(gpuSensor.value) ? gpuSensor.value : 0
    readonly property bool hasGpu: Number.isFinite(gpuSensor.value)

    function rate(kib) {
        if (kib < 1024) return Math.round(kib) + " KB/s"
        return (kib / 1024).toFixed(1) + " MB/s"
    }

    property var cpuHistory: []

    Timer {
        id: historyTimer
        interval: 2000
        running: stats.active
        repeat: true
        onTriggered: {
            var arr = stats.cpuHistory.slice()
            arr.push(stats.cpu)
            if (arr.length > 30) arr = arr.slice(arr.length - 30)
            stats.cpuHistory = arr
        }
    }
}
