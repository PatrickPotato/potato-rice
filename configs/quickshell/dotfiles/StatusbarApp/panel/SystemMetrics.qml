import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Métricas del sistema sin depender de herramientas externas para CPU y RAM:
// se leen /proc/stat y /proc/meminfo. El disco usa `df` una vez por minuto y la
// batería viene de UPower. Todo se detiene cuando el panel está cerrado.
Item {
    id: root

    visible: false
    width: 0
    height: 0

    property bool active: false

    // --- CPU ---
    property bool cpuAvailable: false
    property real cpuPercent: 0
    property int cpuSamples: 0
    property real _prevTotal: -1
    property real _prevIdle: -1

    // --- RAM ---
    property bool ramAvailable: false
    property int memSamples: 0
    property real ramTotalBytes: 0
    property real ramAvailableBytes: 0
    property real ramUsedBytes: 0
    property real ramPercent: 0

    // --- Swap ---
    property bool swapAvailable: false
    property real swapTotalBytes: 0
    property real swapFreeBytes: 0
    property real swapUsedBytes: 0
    property real swapPercent: 0

    // --- Memoria conjunta (RAM + swap) ---
    // Solo se publica cuando ambas lecturas son fiables; así la interfaz puede
    // mostrar "No disponible" en vez de una suma inventada.
    readonly property bool memoryCombinedAvailable: root.ramAvailable
        && root.swapAvailable
    readonly property real memoryCombinedUsedBytes: root.memoryCombinedAvailable
        ? root.ramUsedBytes + root.swapUsedBytes : 0
    readonly property real memoryCombinedTotalBytes: root.memoryCombinedAvailable
        ? root.ramTotalBytes + root.swapTotalBytes : 0
    readonly property real memoryCombinedPercent: root.memoryCombinedAvailable
        && root.memoryCombinedTotalBytes > 0
        ? (root.memoryCombinedUsedBytes / root.memoryCombinedTotalBytes) * 100
        : 0

    // --- Disco (raíz) ---
    property bool diskAvailable: false
    property bool diskAttempted: false
    property real diskTotalBytes: 0
    property real diskUsedBytes: 0
    property real diskPercent: 0

    // --- Batería (UPower) ---
    readonly property var batteryDevice: UPower.displayDevice
    readonly property var batteryDevices: {
        let values = (UPower.devices && UPower.devices.values)
            ? UPower.devices.values : []
        let result = []
        for (let i = 0; i < values.length; i++) {
            let device = values[i]
            if (device && device.isPresent && device.isLaptopBattery)
                result.push(device)
        }
        return result
    }
    readonly property int batteryCount: root.batteryDevices.length
    readonly property bool hasBattery: root.batteryDevice !== null
        && root.batteryDevice !== undefined
        && root.batteryDevice.ready === true
        && root.batteryDevice.isPresent === true
        && root.batteryDevice.isLaptopBattery === true
    // UPower expone la carga como fracción 0..1. La interfaz trabaja en 0..100
    // y se protege de valores no finitos.
    readonly property real batteryPercent: root.hasBattery
        ? Math.max(0, Math.min(100, Number(root.batteryDevice.percentage) * 100))
        : 0
    readonly property int batteryState: root.hasBattery
        ? root.batteryDevice.state : -1
    readonly property bool batteryCharging: root.batteryState
        === UPowerDeviceState.Charging
    readonly property bool batteryPluggedIn: !UPower.onBattery
    readonly property bool batteryFull: root.hasBattery
        && root.batteryState === UPowerDeviceState.FullyCharged
    readonly property string batteryStateLabel: {
        if (!root.hasBattery)
            return ""
        switch (root.batteryState) {
        case UPowerDeviceState.Charging:          return "Cargando"
        case UPowerDeviceState.Discharging:       return "Descargando"
        case UPowerDeviceState.FullyCharged:      return "Carga completa"
        case UPowerDeviceState.PendingCharge:     return "Carga pendiente"
        case UPowerDeviceState.PendingDischarge:  return "Descarga pendiente"
        case UPowerDeviceState.Empty:             return "Vacía"
        default:                                  return "Estado desconocido"
        }
    }
    readonly property string batteryTimeLabel: {
        if (!root.hasBattery)
            return ""
        if (root.batteryState === UPowerDeviceState.Charging
                && root.batteryDevice.timeToFull > 0)
            return root.formatDuration(root.batteryDevice.timeToFull) + " para completar"
        if (root.batteryState === UPowerDeviceState.Discharging
                && root.batteryDevice.timeToEmpty > 0)
            return root.formatDuration(root.batteryDevice.timeToEmpty) + " restantes"
        return ""
    }

    onActiveChanged: {
        if (active) {
            refreshCpu()
            refreshDisk()
        }
    }

    Timer {
        interval: 3000
        running: root.active
        repeat: true
        onTriggered: root.refreshCpu()
    }

    Timer {
        interval: 60000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshDisk()
    }

    Process {
        id: cpuProc
        command: ["cat", "/proc/stat"]
        stdout: StdioCollector {
            onStreamFinished: root.parseCpu(this.text)
        }
    }

    Process {
        id: memProc
        command: ["cat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: root.parseMem(this.text)
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "--output=used,size,pcent", "/"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDisk(this.text)
        }
        onExited: function(code) {
            root.diskAttempted = true
            if (code !== 0) {
                root.diskAvailable = false
                console.warn("Panel: no se pudo consultar el uso de disco.")
            }
        }
    }

    function refreshCpu(): void {
        if (!root.active)
            return
        if (!cpuProc.running)
            cpuProc.running = true
        if (!memProc.running)
            memProc.running = true
    }

    function refreshDisk(): void {
        if (!root.active)
            return
        if (!diskProc.running)
            diskProc.running = true
    }

    function parseCpu(text): void {
        root.cpuSamples++
        let line = text.split("\n")[0] || ""
        let parts = line.trim().split(/\s+/)
        if (parts.length < 5 || parts[0] !== "cpu") {
            root.cpuAvailable = false
            return
        }

        let total = 0
        for (let i = 1; i < parts.length; i++)
            total += Number(parts[i])

        // idle + iowait: el tiempo que la CPU no estuvo haciendo trabajo.
        let idle = Number(parts[4]) + (parts.length > 5 ? Number(parts[5]) : 0)

        if (root._prevTotal >= 0 && total > root._prevTotal) {
            let deltaTotal = total - root._prevTotal
            let deltaIdle = idle - root._prevIdle
            root.cpuPercent = Math.max(0, Math.min(100,
                (1 - deltaIdle / deltaTotal) * 100))
            root.cpuAvailable = true
        }

        root._prevTotal = total
        root._prevIdle = idle
    }

    function parseMem(text): void {
        root.memSamples++
        let total = 0
        let free = 0
        let available = -1
        let swapTotal = 0
        let swapFree = -1
        let lines = text.split("\n")

        for (let i = 0; i < lines.length; i++) {
            let line = lines[i]
            if (line.indexOf("MemTotal:") === 0)
                total = Number(line.trim().split(/\s+/)[1])
            else if (line.indexOf("MemFree:") === 0)
                free = Number(line.trim().split(/\s+/)[1])
            else if (line.indexOf("MemAvailable:") === 0)
                available = Number(line.trim().split(/\s+/)[1])
            else if (line.indexOf("SwapTotal:") === 0)
                swapTotal = Number(line.trim().split(/\s+/)[1])
            else if (line.indexOf("SwapFree:") === 0)
                swapFree = Number(line.trim().split(/\s+/)[1])
        }

        if (available < 0)
            available = free

        if (!isFinite(total) || total <= 0 || !isFinite(available)) {
            root.ramAvailable = false
        } else {
            root.ramTotalBytes = total * 1024
            root.ramAvailableBytes = available * 1024
            root.ramUsedBytes = Math.max(0, (total - available) * 1024)
            root.ramPercent = Math.max(0, Math.min(100,
                (1 - available / total) * 100))
            root.ramAvailable = true
        }

        // SwapTotal = 0 significa que no hay swap configurada; no es un fallo
        // de lectura y la interfaz lo distingue de "No disponible".
        if (isFinite(swapTotal) && swapTotal > 0
                && isFinite(swapFree) && swapFree >= 0) {
            root.swapTotalBytes = swapTotal * 1024
            root.swapFreeBytes = Math.min(swapTotal, swapFree) * 1024
            root.swapUsedBytes = Math.max(0,
                (swapTotal - Math.min(swapTotal, swapFree)) * 1024)
            root.swapPercent = Math.max(0, Math.min(100,
                (1 - Math.min(swapTotal, swapFree) / swapTotal) * 100))
            root.swapAvailable = true
        } else {
            root.swapAvailable = false
            root.swapTotalBytes = isFinite(swapTotal) ? swapTotal * 1024 : 0
            root.swapFreeBytes = 0
            root.swapUsedBytes = 0
            root.swapPercent = 0
        }
    }

    function parseDisk(text): void {
        root.diskAttempted = true
        let lines = text.trim().split("\n")
        if (lines.length < 2) {
            root.diskAvailable = false
            return
        }

        let parts = lines[lines.length - 1].trim().split(/\s+/)
        if (parts.length < 3) {
            root.diskAvailable = false
            return
        }

        let used = Number(parts[0])
        let total = Number(parts[1])
        if (!isFinite(used) || !isFinite(total) || total <= 0) {
            root.diskAvailable = false
            return
        }

        root.diskUsedBytes = used
        root.diskTotalBytes = total
        root.diskPercent = Math.max(0, Math.min(100, (used / total) * 100))
        root.diskAvailable = true
    }

    function formatDuration(seconds): string {
        let total = Math.round(Number(seconds))
        if (!isFinite(total) || total <= 0)
            return ""
        let hours = Math.floor(total / 3600)
        let minutes = Math.round((total % 3600) / 60)
        if (hours > 0)
            return hours + " h " + minutes + " min"
        return Math.max(1, minutes) + " min"
    }

    function formatBytes(bytes): string {
        let value = Number(bytes)
        if (!isFinite(value) || value < 0)
            return "—"
        if (value === 0)
            return "0 B"
        let gib = value / (1024 * 1024 * 1024)
        if (gib >= 1)
            return gib.toFixed(1) + " GB"
        let mib = value / (1024 * 1024)
        return Math.round(mib) + " MB"
    }
}
