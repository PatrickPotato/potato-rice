import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "countries.js" as Countries
import qs.CustomTheme

// Clima: estado actual de Open-Meteo. La ubicación se elige con país + ciudad
// (geocodificación de Open-Meteo, sin clave de API); si aún no hay ninguna se
// muestra el selector en lugar de inventar coordenadas.
Item {
    id: root

    property var weather
    property string configPath
    property string countryCode: ""
    property string city: ""
    property string region: ""

    // Se abre el selector al pulsar "Cambiar ubicación" (o solo cuando no hay
    // ninguna configurada).
    property bool editing: false

    property string cityQuery: ""
    property bool countryOpen: false
    property bool searching: false
    property string searchError: ""
    property var results: []

    signal locationSelected(string latitude, string longitude, string label,
        string countryCode, string city, string region)

    function isConfiguredWeather(): bool {
        return root.weather && root.weather.status !== "unconfigured"
    }

    function countryName(code): string {
        let index = Countries.indexOfCode(code)
        return index > 0 ? Countries.countries[index - 1].name
            : (code !== "" ? code : "Selecciona un país")
    }

    function scheduleSearch(): void {
        root.searchError = ""
        if (root.cityQuery.trim().length < 2) {
            searchTimer.stop()
            root.results = []
            return
        }
        searchTimer.restart()
    }

    function searchCities(): void {
        let query = root.cityQuery.trim()
        if (root.countryCode === "") {
            root.searchError = "Elige primero un país."
            return
        }
        if (query.length < 2) {
            root.searchError = "Escribe al menos dos letras."
            return
        }

        if (geocodeProc.running)
            geocodeProc.running = false

        root.searching = true
        root.searchError = ""
        let url = "https://geocoding-api.open-meteo.com/v1/search"
            + "?name=" + encodeURIComponent(query)
            + "&count=8&language=es&format=json"
            + "&countryCode=" + encodeURIComponent(root.countryCode)
        geocodeProc.command = ["curl", "-fsS", "--max-time", "12", url]
        geocodeProc.running = true
    }

    function parseGeocode(text): void {
        root.searching = false
        let data
        try {
            data = JSON.parse(text)
        } catch (e) {
            root.searchError = "No se pudo leer la respuesta de búsqueda."
            return
        }

        let list = (data && data.results) ? data.results : []
        let mapped = []
        for (let i = 0; i < list.length; i++) {
            let item = list[i]
            let latitude = Number(item.latitude)
            let longitude = Number(item.longitude)
            if (!isFinite(latitude) || !isFinite(longitude))
                continue

            let admin = String(item.admin1 || "")
            let country = String(item.country || "")
            let name = String(item.name || "")
            if (name === "")
                continue

            let label = name
            if (admin !== "")
                label += ", " + admin
            else if (country !== "")
                label += ", " + country

            mapped.push({
                name: name,
                admin1: admin,
                country: country,
                countryCode: String(item.country_code || root.countryCode),
                latitude: latitude,
                longitude: longitude,
                label: label
            })
        }

        root.results = mapped
        if (mapped.length === 0)
            root.searchError = "No se encontraron ciudades. Prueba con otro nombre."
    }

    function choose(result): void {
        if (!result)
            return
        root.editing = false
        root.countryOpen = false
        root.results = []
        root.searchError = ""
        root.cityQuery = ""
        root.locationSelected(result.latitude, result.longitude, result.label,
            result.countryCode, result.name, result.admin1)
    }

    function openEditor(): void {
        root.editing = true
        root.countryOpen = false
        root.searchError = ""
        root.results = []
        root.cityQuery = ""
        cityInput.text = ""
    }

    onCountryCodeChanged: {
        root.results = []
        root.searchError = ""
        if (root.editing && root.cityQuery.trim().length >= 2)
            searchTimer.restart()
    }

    Timer {
        id: searchTimer
        interval: 450
        onTriggered: root.searchCities()
    }

    // Red de seguridad para que curl no deje la búsqueda colgada.
    Timer {
        id: geocodeTimeout
        interval: 15000
        running: root.searching
        onTriggered: {
            if (!root.searching)
                return
            if (geocodeProc.running)
                geocodeProc.running = false
            root.searching = false
            root.searchError = "La búsqueda tardó demasiado. Comprueba la conexión."
        }
    }

    Process {
        id: geocodeProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: root.parseGeocode(this.text)
        }
        property bool wasStarted: false

        onStarted: {
            wasStarted = true
            geocodeTimeout.restart()
        }
        onExited: function(code) {
            wasStarted = false
            if (code !== 0 && root.searching) {
                root.searching = false
                root.searchError = "No se pudo buscar ciudades. Comprueba la conexión."
            }
        }
        onRunningChanged: {
            if (!running && !wasStarted && root.searching) {
                root.searching = false
                root.searchError = "No se pudo iniciar la búsqueda (¿curl instalado?)."
            }
        }
    }

    component DetailTile: PanelCard {
        id: tile

        property string label: ""
        property string value: ""

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: tile.label
                color: Theme.on_background
                opacity: 0.55
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: tile.value
                color: Theme.primary
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.bold: true
                elide: Text.ElideRight
            }
        }
    }

    function temperatureValue(): string {
        if (!root.weather || !isFinite(root.weather.temperature))
            return "—"
        return Math.round(root.weather.temperature)
    }

    function rangeValue(): string {
        if (!root.weather || !isFinite(root.weather.tempMin)
                || !isFinite(root.weather.tempMax))
            return "—"
        return Math.round(root.weather.tempMin) + "° / "
            + Math.round(root.weather.tempMax) + "°"
    }

    function windValue(): string {
        if (!root.weather || !isFinite(root.weather.windSpeed))
            return "—"
        return root.weather.windSpeed.toFixed(1) + " km/h"
    }

    function humidityValue(): string {
        if (!root.weather || !isFinite(root.weather.humidity))
            return "—"
        return Math.round(root.weather.humidity) + " %"
    }

    function feelsLikeValue(): string {
        if (!root.weather || !isFinite(root.weather.apparentTemperature))
            return "—"
        return Math.round(root.weather.apparentTemperature)
            + root.weather.unitLabel
    }

    // --- SELECTOR DE UBICACIÓN / SIN CONFIGURAR ---
    ColumnLayout {
        anchors.fill: parent
        visible: root.editing || !root.isConfiguredWeather()
        spacing: 10

        PanelCard {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    WeatherIcon {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        category: "partly"
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: root.isConfiguredWeather()
                                ? "Cambiar ubicación" : "Configurar el clima"
                            color: Theme.on_background
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                        }

                        Text {
                            text: "Open-Meteo · sin clave de API"
                            color: Theme.on_background
                            opacity: 0.55
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "País"
                    color: Theme.on_background
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }

                Rectangle {
                    id: countryField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    // Por encima de los campos siguientes mientras la lista
                    // desplegable está abierta.
                    z: root.countryOpen ? 10 : 0
                    radius: 8
                    color: Theme.surface_container_highest
                    border.width: 1
                    border.color: countryMouse.containsMouse || root.countryOpen
                        ? Theme.primary
                        : Qt.rgba(Theme.primary.r, Theme.primary.g,
                            Theme.primary.b, 0.22)

                    Text {
                        anchors.left: parent.left
                        anchors.right: chevron.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        text: root.countryName(root.countryCode)
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        id: chevron
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.countryOpen ? "▲" : "▼"
                        color: Theme.primary
                        font.pixelSize: 9
                    }

                    MouseArea {
                        id: countryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.countryOpen = !root.countryOpen
                    }

                    // Lista superpuesta: no empuja el resto del formulario.
                    Rectangle {
                        anchors.top: parent.bottom
                        anchors.topMargin: 3
                        width: parent.width
                        height: root.countryOpen ? 176 : 0
                        visible: root.countryOpen
                        z: 50
                        radius: 8
                        clip: true
                        color: Theme.surface_container_high
                        border.width: 1
                        border.color: Qt.rgba(Theme.primary.r, Theme.primary.g,
                            Theme.primary.b, 0.35)

                        ListView {
                            anchors.fill: parent
                            anchors.margins: 3
                            clip: true
                            model: Countries.countries
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                required property var modelData

                                width: ListView.view.width
                                height: 28
                                radius: 5
                                color: countryItemMouse.containsMouse
                                    ? Theme.primary : "transparent"

                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    text: modelData.name
                                    color: countryItemMouse.containsMouse
                                        ? Theme.background : Theme.on_background
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: countryItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.countryCode = modelData.code
                                        root.countryOpen = false
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Ciudad"
                    color: Theme.on_background
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    Layout.topMargin: 2
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 8
                    color: Theme.surface_container_highest
                    border.width: 1
                    border.color: cityInput.activeFocus
                        ? Theme.primary
                        : Qt.rgba(Theme.primary.r, Theme.primary.g,
                            Theme.primary.b, 0.22)

                    TextInput {
                        id: cityInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        selectByMouse: true
                        clip: true
                        onTextChanged: {
                            root.cityQuery = text
                            root.scheduleSearch()
                        }
                        Keys.onReturnPressed: root.searchCities()
                        Keys.onEscapePressed: {
                            if (root.isConfiguredWeather())
                                root.editing = false
                        }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        visible: cityInput.text === ""
                        text: "Escribe una ciudad"
                        color: Theme.on_background
                        opacity: 0.4
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.searching ? "Buscando…"
                        : (root.searchError !== ""
                            ? root.searchError
                            : (root.results.length > 0
                                ? root.results.length + " coincidencias" : ""))
                    color: root.searchError !== ""
                        ? Theme.error : Theme.on_background
                    opacity: root.searchError !== "" ? 0.95 : 0.5
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.results.length > 0
                    clip: true
                    spacing: 4
                    model: root.results
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        required property var modelData

                        width: ListView.view.width
                        height: 36
                        radius: 7
                        color: resultMouse.containsMouse
                            ? Theme.surface_container_high
                            : Theme.surface_container_lowest
                        border.width: 1
                        border.color: resultMouse.containsMouse
                            ? Theme.primary
                            : Qt.rgba(Theme.primary.r, Theme.primary.g,
                                Theme.primary.b, 0.15)

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.label
                            color: Theme.on_background
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: resultMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.choose(modelData)
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                    visible: root.results.length === 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Se guardará como ubicación del clima."
                        color: Theme.on_background
                        opacity: 0.4
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    PanelButton {
                        visible: root.isConfiguredWeather()
                        text: "Cancelar"
                        onClicked: root.editing = false
                    }
                }
            }
        }
    }

    // --- ERROR ---
    ColumnLayout {
        anchors.fill: parent
        visible: !root.editing && root.weather
            && root.weather.status === "error"
        spacing: 10

        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 172

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: "Clima no disponible"
                    color: Theme.on_background
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.bold: true
                }

                Text {
                    Layout.fillWidth: true
                    text: root.weather ? root.weather.errorMessage : ""
                    color: Theme.on_background
                    opacity: 0.65
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }

                Text {
                    Layout.fillWidth: true
                    text: "Comprueba tu conexión y que la ubicación sea válida."
                    color: Theme.on_background
                    opacity: 0.45
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    PanelButton {
                        text: "Reintentar"
                        onClicked: if (root.weather) root.weather.refresh(true)
                    }

                    PanelButton {
                        text: "Cambiar ubicación"
                        onClicked: root.openEditor()
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }

    // --- DATOS ---
    ColumnLayout {
        anchors.fill: parent
        visible: !root.editing && root.weather
            && (root.weather.status === "ready" || root.weather.status === "loading")
        spacing: 10

        PanelCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 156

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                WeatherIcon {
                    Layout.preferredWidth: 78
                    Layout.preferredHeight: 78
                    category: root.weather ? root.weather.conditionCategory : "cloud"
                    night: root.weather ? !root.weather.isDay : false
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        spacing: 2

                        Text {
                            text: root.weather && root.weather.status === "ready"
                                ? root.temperatureValue() : "…"
                            color: Theme.primary
                            font.family: Theme.fontFamily
                            font.pixelSize: 40
                            font.bold: true
                        }

                        Text {
                            text: root.weather ? root.weather.unitLabel : "°C"
                            color: Theme.primary
                            opacity: 0.7
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 8
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.weather && root.weather.status === "ready"
                            ? root.weather.conditionLabel : "Actualizando…"
                        color: Theme.on_background
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.weather ? root.weather.locationLabel : ""
                        color: Theme.on_background
                        opacity: 0.55
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            DetailTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                label: "Sensación"
                value: root.feelsLikeValue()
            }

            DetailTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                label: "Humedad"
                value: root.humidityValue()
            }

            DetailTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                label: "Viento"
                value: root.windValue()
            }

            DetailTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                label: "Mín / máx"
                value: root.rangeValue()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.weather && root.weather.lastUpdatedLabel !== ""
                    ? "Actualizado " + root.weather.lastUpdatedLabel : ""
                color: Theme.on_background
                opacity: 0.45
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PanelButton {
                text: "Ubicación"
                onClicked: root.openEditor()
            }

            PanelButton {
                text: "Actualizar"
                onClicked: if (root.weather) root.weather.refresh(true)
            }
        }

        Item { Layout.fillHeight: true }
    }
}
