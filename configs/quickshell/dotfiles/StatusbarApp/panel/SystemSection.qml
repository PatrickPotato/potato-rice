import QtQuick
import QtQuick.Layouts
import qs.CustomTheme

// Sistema: CPU, memoria, disco raíz y batería. Las métricas que no se pueden
// leer se muestran como "No disponible" en vez de inventar un valor.
Item {
    id: root

    property var metrics

    function cpuValue(): string {
        return (root.metrics && root.metrics.cpuAvailable)
            ? Math.round(root.metrics.cpuPercent) + " %" : "—"
    }

    function cpuDetail(): string {
        if (!root.metrics)
            return "No disponible"
        if (root.metrics.cpuAvailable)
            return "Uso medio de los últimos segundos"
        return root.metrics.cpuSamples > 2 ? "No disponible" : "Midiendo…"
    }

    function ramValue(): string {
        return (root.metrics && root.metrics.ramAvailable)
            ? Math.round(root.metrics.ramPercent) + " %" : "—"
    }

    function ramDetail(): string {
        if (!root.metrics)
            return "No disponible"
        if (root.metrics.ramAvailable) {
            return "Física: " + root.metrics.formatBytes(root.metrics.ramUsedBytes)
                + " de " + root.metrics.formatBytes(root.metrics.ramTotalBytes)
        }
        return root.metrics.memSamples > 0 ? "No disponible" : "Midiendo…"
    }

    function swapValue(): string {
        if (!root.metrics)
            return "—"
        if (root.metrics.swapAvailable)
            return Math.round(root.metrics.swapPercent) + " %"
        return root.metrics.memSamples > 0
            && root.metrics.swapTotalBytes === 0 ? "Sin swap" : "—"
    }

    function swapDetail(): string {
        if (!root.metrics)
            return "No disponible"
        if (root.metrics.swapAvailable) {
            return "Swap: " + root.metrics.formatBytes(root.metrics.swapUsedBytes)
                + " de " + root.metrics.formatBytes(root.metrics.swapTotalBytes)
        }
        if (root.metrics.memSamples > 0 && root.metrics.swapTotalBytes === 0)
            return "Swap: no configurada"
        return root.metrics.memSamples > 0 ? "Swap: no disponible" : "Midiendo…"
    }

    function combinedDetail(): string {
        if (!root.metrics)
            return "Conjunta: no disponible"
        if (root.metrics.memoryCombinedAvailable) {
            return "Conjunta: "
                + root.metrics.formatBytes(root.metrics.memoryCombinedUsedBytes)
                + " de "
                + root.metrics.formatBytes(root.metrics.memoryCombinedTotalBytes)
                + " · " + Math.round(root.metrics.memoryCombinedPercent) + " %"
        }
        return "Conjunta: no disponible"
    }

    function diskValue(): string {
        return (root.metrics && root.metrics.diskAvailable)
            ? Math.round(root.metrics.diskPercent) + " %" : "—"
    }

    function diskDetail(): string {
        if (!root.metrics)
            return "No disponible"
        if (root.metrics.diskAvailable) {
            return root.metrics.formatBytes(root.metrics.diskUsedBytes) + " de "
                + root.metrics.formatBytes(root.metrics.diskTotalBytes)
                + " en la raíz"
        }
        return root.metrics.diskAttempted ? "No disponible" : "Consultando…"
    }

    function batteryValue(): string {
        return (root.metrics && root.metrics.hasBattery)
            ? Math.round(root.metrics.batteryPercent) + " %" : "—"
    }

    function batteryDetail(): string {
        if (!root.metrics || !root.metrics.hasBattery)
            return "No disponible"
        // Frase exacta pedida para el caso de batería llena y aún conectada.
        if (root.metrics.batteryFull && root.metrics.batteryPluggedIn)
            return "Carga total, conectada a la corriente"
        let parts = [root.metrics.batteryStateLabel]
        if (root.metrics.batteryTimeLabel !== "")
            parts.push(root.metrics.batteryTimeLabel)
        if (root.metrics.batteryCount > 1)
            parts.push(root.metrics.batteryCount + " baterías")
        return parts.join(" · ")
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // CPU.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 76

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Procesador"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.cpuValue()
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 7
                    value: (root.metrics && root.metrics.cpuAvailable)
                        ? root.metrics.cpuPercent / 100 : 0
                }

                Text {
                    Layout.fillWidth: true
                    text: root.cpuDetail()
                    color: Theme.on_background
                    opacity: 0.5
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }

        // Memoria: RAM física y swap se muestran por separado, con una línea
        // conjunta solo cuando ambas medidas son fiables.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 118

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Memoria"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.ramValue()
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 7
                    value: (root.metrics && root.metrics.ramAvailable)
                        ? root.metrics.ramPercent / 100 : 0
                }

                Text {
                    Layout.fillWidth: true
                    text: root.ramDetail()
                    color: Theme.on_background
                    opacity: 0.55
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 1

                    Text {
                        text: "Swap"
                        color: Theme.on_background
                        opacity: 0.7
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.swapValue()
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    value: (root.metrics && root.metrics.swapAvailable)
                        ? root.metrics.swapPercent / 100 : 0
                    accent: Theme.tertiary
                }

                Text {
                    Layout.fillWidth: true
                    text: root.swapDetail()
                    color: Theme.on_background
                    opacity: 0.5
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.combinedDetail()
                    color: Theme.on_background
                    opacity: 0.4
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }
        }

        // Disco.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 76

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Disco (raíz)"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.diskValue()
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 7
                    value: (root.metrics && root.metrics.diskAvailable)
                        ? root.metrics.diskPercent / 100 : 0
                }

                Text {
                    Layout.fillWidth: true
                    text: root.diskDetail()
                    color: Theme.on_background
                    opacity: 0.5
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }

        // Batería, solo si el equipo la expone.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 76
            visible: root.metrics && root.metrics.hasBattery

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Batería"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.batteryValue()
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 7
                    value: (root.metrics && root.metrics.hasBattery)
                        ? root.metrics.batteryPercent / 100 : 0
                    accent: (root.metrics && root.metrics.batteryCharging)
                        ? Theme.tertiary : Theme.primary
                }

                Text {
                    Layout.fillWidth: true
                    text: root.batteryDetail()
                    color: Theme.on_background
                    opacity: 0.5
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
