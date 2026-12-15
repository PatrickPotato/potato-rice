import QtQuick
import QtQuick.Layouts
import qs.CustomTheme
import "MediaMetadata.js" as MediaMetadata

// Resumen: reloj grande, clima, reproducción actual y carga del sistema.
// Cada bloque es pulsable y lleva a la sección correspondiente.
Item {
    id: root

    property var now
    property var weather
    property var metrics
    property var media

    signal sectionRequested(string name)

    readonly property var dayNames: [
        "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"
    ]
    readonly property var monthNames: [
        "enero", "febrero", "marzo", "abril", "mayo", "junio",
        "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
    ]

    function longDate(date): string {
        if (!date)
            return ""
        let d = new Date(date)
        return root.dayNames[d.getDay()] + ", " + d.getDate()
            + " de " + root.monthNames[d.getMonth()]
            + " de " + d.getFullYear()
    }

    function weatherTitle(): string {
        if (!root.weather || root.weather.status === "unconfigured")
            return "Clima"
        if (root.weather.status === "loading")
            return "Actualizando clima…"
        if (root.weather.status === "error")
            return "Clima no disponible"
        return "Clima · " + root.weather.locationLabel
    }

    function weatherDetail(): string {
        if (!root.weather || root.weather.status === "unconfigured")
            return "Configura tu ubicación en la sección Clima"
        if (root.weather.status === "loading")
            return "Consultando Open-Meteo"
        if (root.weather.status === "error")
            return root.weather.errorMessage

        let detail = root.weather.conditionLabel
        if (isFinite(root.weather.tempMax) && isFinite(root.weather.tempMin)) {
            detail += " · " + Math.round(root.weather.tempMin) + "° / "
                + Math.round(root.weather.tempMax) + "°"
        }
        return detail
    }

    function weatherValue(): string {
        if (!root.weather || root.weather.status !== "ready"
                || !isFinite(root.weather.temperature))
            return "—"
        return Math.round(root.weather.temperature) + root.weather.unitLabel
    }

    function mediaTitle(): string {
        if (!root.media || !root.media.hasPlayer)
            return "Sin reproducción"
        return root.media.title || "Sin título"
    }

    function mediaDetail(): string {
        if (!root.media || !root.media.hasPlayer)
            return "Abre un reproductor compatible con MPRIS"
        let parts = []
        if (root.media.artist !== "")
            parts.push(root.media.artist)
        if (!root.media.playing)
            parts.push("En pausa")
        else if (root.media.identity !== "")
            parts.push(root.media.identity)
        return parts.join(" · ")
    }

    function cpuValue(): string {
        if (!root.metrics || !root.metrics.cpuAvailable)
            return "—"
        return Math.round(root.metrics.cpuPercent) + " %"
    }

    function ramValue(): string {
        if (!root.metrics || !root.metrics.ramAvailable)
            return "—"
        return Math.round(root.metrics.ramPercent) + " %"
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Reloj y fecha.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 92

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.now
                        ? Qt.formatDateTime(root.now, "HH:mm:ss") : ""
                    color: Theme.primary
                    font.family: Theme.fontFamily
                    font.pixelSize: 40
                    font.bold: true
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.longDate(root.now)
                    color: Theme.on_background
                    opacity: 0.75
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }
        }

        // Clima.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            interactive: true
            onClicked: root.sectionRequested("weather")

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                WeatherIcon {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    category: root.weather ? root.weather.conditionCategory : "cloud"
                    night: root.weather ? !root.weather.isDay : false
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: root.weatherTitle()
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.weatherDetail()
                        color: Theme.on_background
                        opacity: 0.6
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: root.weatherValue()
                    color: Theme.primary
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    font.bold: true
                }

                Text {
                    text: "›"
                    color: Theme.primary
                    opacity: 0.45
                    font.pixelSize: 20
                }
            }
        }

        // Reproducción.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 76
            interactive: true
            onClicked: root.sectionRequested("media")

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    radius: 6
                    color: Theme.surface_container_high
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: root.media ? root.media.artSource : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "♪"
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        visible: !root.media || root.media.artSource === ""
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: root.mediaTitle()
                        color: Theme.on_background
                        font.family: MediaMetadata.fontFamilyFor(
                            root.mediaTitle(), Theme.fontFamily, Theme.cjkFontFamily)
                        font.pixelSize: 14
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.mediaDetail()
                        color: Theme.on_background
                        opacity: 0.6
                        font.family: MediaMetadata.fontFamilyFor(
                            root.mediaDetail(), Theme.fontFamily, Theme.cjkFontFamily)
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "›"
                    color: Theme.primary
                    opacity: 0.45
                    font.pixelSize: 20
                }
            }
        }

        // Sistema.
        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 86
            interactive: true
            onClicked: root.sectionRequested("system")

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Sistema"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Ver detalles"
                        color: Theme.primary
                        opacity: 0.7
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "CPU"
                                color: Theme.on_background
                                opacity: 0.7
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.cpuValue()
                                color: Theme.primary
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        ProgressBar {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            value: (root.metrics && root.metrics.cpuAvailable)
                                ? root.metrics.cpuPercent / 100 : 0
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "RAM"
                                color: Theme.on_background
                                opacity: 0.7
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.ramValue()
                                color: Theme.primary
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        ProgressBar {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            value: (root.metrics && root.metrics.ramAvailable)
                                ? root.metrics.ramPercent / 100 : 0
                        }
                    }
                }
            }
        }
    }
}
