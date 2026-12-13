import QtQuick
import Quickshell
import Quickshell.Io

// Clima actual con Open-Meteo. No usa clave de API y no intenta adivinar la
// ubicación: si no hay latitud/longitud configuradas se queda en el estado
// "unconfigured" y la interfaz explica qué escribir en config.json.
Item {
    id: root

    visible: false
    width: 0
    height: 0

    property bool active: false

    // Texto tal cual viene de config.json. Se convierte a número aquí para que
    // una cadena vacía signifique "sin configurar" y no 0.
    property string latitudeText: ""
    property string longitudeText: ""
    property string locationName: ""
    property string units: "celsius"
    property int refreshMinutes: 15

    readonly property real latitude: root.latitudeText.trim() === ""
        ? NaN : Number(root.latitudeText)
    readonly property real longitude: root.longitudeText.trim() === ""
        ? NaN : Number(root.longitudeText)
    readonly property bool configured: isFinite(root.latitude)
        && isFinite(root.longitude)

    // unconfigured | loading | ready | error
    property string status: "unconfigured"
    property string errorMessage: ""
    property double lastSuccess: 0
    property double _lastAttempt: 0

    property real temperature: NaN
    property real apparentTemperature: NaN
    property real humidity: NaN
    property real windSpeed: NaN
    property real tempMax: NaN
    property real tempMin: NaN
    property int weatherCode: -1
    property bool isDay: true

    readonly property string unitLabel: root.units === "fahrenheit" ? "°F" : "°C"
    readonly property string locationLabel: root.locationName.trim() !== ""
        ? root.locationName.trim() : "Ubicación configurada"
    readonly property string lastUpdatedLabel: root.lastSuccess > 0
        ? Qt.formatDateTime(new Date(root.lastSuccess), "HH:mm") : ""

    readonly property string conditionLabel: root.conditionFor(root.weatherCode).label
    readonly property string conditionCategory: root.conditionFor(root.weatherCode).category

    onConfiguredChanged: {
        if (configured)
            refresh(true)
        else
            status = "unconfigured"
    }

    onActiveChanged: {
        if (active && root.configured) {
            // Al abrir el panel no se vuelve a pedir el clima si acaba de
            // actualizarse; refresh() aplica esa espera.
            root.refresh(false)
        }
    }

    // Latitud y longitud se actualizan por separado al guardar una ubicación.
    // Este pequeño retardo evita pedir el clima con una mezcla de coordenadas
    // viejas y nuevas.
    Timer {
        id: locationRefresh
        interval: 350
        onTriggered: {
            if (!root.active || !root.configured)
                return
            if (weatherProc.running)
                weatherProc.running = false
            root.refresh(true)
        }
    }

    onLatitudeTextChanged: locationRefresh.restart()
    onLongitudeTextChanged: locationRefresh.restart()

    Component.onCompleted: {
        if (root.active && root.configured)
            root.refresh(true)
    }

    Timer {
        interval: Math.max(1, root.refreshMinutes) * 60000
        running: root.active && root.configured
        repeat: true
        onTriggered: root.refresh(true)
    }

    Process {
        id: weatherProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        onExited: function(code) {
            if (code !== 0 && root.status === "loading") {
                root.status = "error"
                root.errorMessage = "No se pudo conectar con el servicio de clima."
            }
        }
    }

    // Red de seguridad: curl puede no existir o quedarse colgado; sin esto el
    // estado se quedaría en "loading" indefinidamente.
    Timer {
        interval: 15000
        running: root.active && root.status === "loading"
        onTriggered: {
            if (root.status !== "loading")
                return
            if (weatherProc.running)
                weatherProc.running = false
            root.fail("El servicio de clima tardó demasiado en responder.")
        }
    }

    function requestUrl(): string {
        let temperatureUnit = root.units === "fahrenheit" ? "fahrenheit" : "celsius"
        return "https://api.open-meteo.com/v1/forecast"
            + "?latitude=" + root.latitude
            + "&longitude=" + root.longitude
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,"
            + "precipitation,weather_code,wind_speed_10m,is_day"
            + "&daily=temperature_2m_max,temperature_2m_min&forecast_days=1"
            + "&timezone=auto&temperature_unit=" + temperatureUnit
            + "&wind_speed_unit=kmh&precipitation_unit=mm"
    }

    function refresh(force): void {
        if (!root.configured) {
            root.status = "unconfigured"
            return
        }
        if (weatherProc.running)
            return

        let now = Date.now()
        if (!force && root.status === "ready"
                && now - root._lastAttempt < 120000)
            return

        root._lastAttempt = now
        root.status = "loading"
        root.errorMessage = ""
        weatherProc.command = ["curl", "-fsS", "--max-time", "12", requestUrl()]
        weatherProc.running = true
    }

    function fail(message): void {
        root.status = "error"
        root.errorMessage = message
    }

    function number(value): real {
        let parsed = Number(value)
        return isFinite(parsed) ? parsed : NaN
    }

    function parse(text): void {
        let data
        try {
            data = JSON.parse(text)
        } catch (e) {
            root.fail("El servicio devolvió una respuesta que no se pudo leer.")
            return
        }

        if (!data || !data.current) {
            root.fail("El servicio no devolvió datos actuales.")
            return
        }

        let current = data.current
        let temperature = root.number(current.temperature_2m)
        if (!isFinite(temperature)) {
            root.fail("El servicio no devolvió una temperatura válida.")
            return
        }

        root.temperature = temperature
        root.apparentTemperature = root.number(current.apparent_temperature)
        root.humidity = root.number(current.relative_humidity_2m)
        root.windSpeed = root.number(current.wind_speed_10m)
        root.weatherCode = isFinite(Number(current.weather_code))
            ? Number(current.weather_code) : -1
        root.isDay = current.is_day === 1

        if (data.daily) {
            let max = data.daily.temperature_2m_max
            let min = data.daily.temperature_2m_min
            root.tempMax = (max && max.length > 0) ? root.number(max[0]) : NaN
            root.tempMin = (min && min.length > 0) ? root.number(min[0]) : NaN
        } else {
            root.tempMax = NaN
            root.tempMin = NaN
        }

        root.lastSuccess = Date.now()
        root.status = "ready"
        root.errorMessage = ""
    }

    function conditionFor(code): var {
        if (code === 0)
            return { label: "Despejado", category: "clear" }
        if (code === 1 || code === 2)
            return { label: "Parcialmente nublado", category: "partly" }
        if (code === 3)
            return { label: "Nublado", category: "cloud" }
        if (code === 45 || code === 48)
            return { label: "Niebla", category: "fog" }
        if (code >= 51 && code <= 57)
            return { label: "Llovizna", category: "rain" }
        if (code >= 61 && code <= 67)
            return { label: "Lluvia", category: "rain" }
        if (code >= 71 && code <= 77)
            return { label: "Nieve", category: "snow" }
        if (code >= 80 && code <= 82)
            return { label: "Chubascos", category: "rain" }
        if (code === 85 || code === 86)
            return { label: "Chubascos de nieve", category: "snow" }
        if (code >= 95 && code <= 99)
            return { label: "Tormenta", category: "storm" }
        return { label: "Condición desconocida", category: "cloud" }
    }
}
