pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.CustomTheme
import "panel"

// Panel del reloj. Sustituye al antiguo desplegable de calendario por un panel
// con cuatro secciones (Resumen, Medios, Sistema, Clima) y conserva el
// calendario como quinta vista interna.
//
// Igual que el calendario anterior, es un Item dentro de la ventana de la barra
// y no una superficie aparte: la barra mantiene un HyprlandFocusGrab mientras
// está abierto, así que solo su propia superficie recibe los clics.
Item {
    id: panel

    property bool isOpen: false
    property real openY: 0
    property bool showPanel: false

    // Espacio para la sombra exterior de la tarjeta.
    property int cardInset: 20

    implicitWidth: 420
    implicitHeight: 540
    width: implicitWidth
    height: implicitHeight
    visible: showPanel

    readonly property real hiddenY: -height - 20
    y: isOpen ? openY : hiddenY

    Behavior on y {
        NumberAnimation {
            duration: 350
            easing.type: Easing.OutQuint
            onRunningChanged: {
                if (!running && !panel.isOpen)
                    panel.showPanel = false
            }
        }
    }

    // --- SECCIONES ---
    property string section: "overview"

    readonly property var sectionKeys: ["overview", "media", "system", "weather"]
    readonly property var sectionLabels: ["Resumen", "Medios", "Sistema", "Clima"]

    function showSection(name): void {
        if (name === "calendar" || panel.sectionKeys.indexOf(name) !== -1)
            panel.section = name
    }

    function nextSection(dir): void {
        let keys = panel.sectionKeys.concat(["calendar"])
        let index = keys.indexOf(panel.section)
        if (index === -1)
            index = 0
        index = (index + dir + keys.length) % keys.length
        panel.section = keys[index]
    }

    // --- CONFIGURACIÓN DEL CLIMA ---
    // Se pasan como texto para distinguir "sin configurar" de 0.
    property string weatherLatitudeText: ""
    property string weatherLongitudeText: ""
    property string weatherLocation: ""
    property string weatherCountryCode: ""
    property string weatherCity: ""
    property string weatherRegion: ""
    property string weatherUnits: "celsius"
    property int weatherRefreshMinutes: 15

    // La sección no se conserva entre aperturas: al cerrar se vuelve a
    // Resumen. openSection() sigue funcionando porque fija la sección después
    // del cierre y antes de abrir.
    onIsOpenChanged: {
        if (isOpen) {
            showPanel = true
            Qt.callLater(function() { keyScope.forceActiveFocus() })
        } else {
            section = "overview"
        }
    }

    signal weatherLocationSelected(string latitude, string longitude,
        string label, string countryCode, string city, string region)
    // El panel no cambia su propio isOpen: la ventana de la barra es la dueña
    // de ese estado. Así el enlace isOpen <-> calendarOpen no se rompe.
    signal closeRequested()

    // --- SERVICIOS ---
    SystemClock {
        id: panelClock
        precision: SystemClock.Seconds
    }

    MediaService {
        id: mediaService
    }

    SystemMetrics {
        id: metricsService
        active: panel.isOpen
    }

    WeatherService {
        id: weatherService
        active: panel.isOpen
        latitudeText: panel.weatherLatitudeText
        longitudeText: panel.weatherLongitudeText
        locationName: panel.weatherLocation
        units: panel.weatherUnits
        refreshMinutes: panel.weatherRefreshMinutes
    }

    // Atajos de teclado. El foco se pide al abrir; ←/→ cambian de sección y
    // Esc cierra el panel (la barra también escucha Esc a nivel de ventana).
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: panel.isOpen

        Keys.onLeftPressed: function(event) {
            panel.nextSection(-1)
            event.accepted = true
        }
        Keys.onRightPressed: function(event) {
            panel.nextSection(1)
            event.accepted = true
        }
        Keys.onDigit1Pressed: function(event) {
            panel.showSection("overview")
            event.accepted = true
        }
        Keys.onDigit2Pressed: function(event) {
            panel.showSection("media")
            event.accepted = true
        }
        Keys.onDigit3Pressed: function(event) {
            panel.showSection("system")
            event.accepted = true
        }
        Keys.onDigit4Pressed: function(event) {
            panel.showSection("weather")
            event.accepted = true
        }
        Keys.onEscapePressed: function(event) {
            panel.closeRequested()
            event.accepted = true
        }
    }

    // Absorbe los clics que caen en la tarjeta pero no en un control, para que
    // no lleguen al MouseArea de la ventana que cierra el panel.
    MouseArea {
        anchors.fill: parent
        anchors.margins: panel.cardInset
        acceptedButtons: Qt.LeftButton | Qt.RightButton
    }

    // --- TARJETA ---
    Item {
        anchors.fill: parent
        anchors.margins: panel.cardInset

        RectangularShadow {
            anchors.fill: cardBg
            radius: cardBg.radius
            blur: 15
            color: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, 0.4)
        }

        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: 10
            opacity: 0.97

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.primary }
                GradientStop { position: 1.0; color: Theme.on_primary }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: parent.radius - anchors.margins
                color: Theme.background
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            // --- PESTAÑAS ---
            RowLayout {
                id: tabs
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { key: "overview", label: "Resumen" },
                        { key: "media", label: "Medios" },
                        { key: "system", label: "Sistema" },
                        { key: "weather", label: "Clima" }
                    ]

                    delegate: Tab {
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        sectionKey: modelData.key
                        label: modelData.label
                        active: panel.section === sectionKey
                        onActivated: panel.showSection(sectionKey)
                    }
                }

                IconTab {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 32
                    active: panel.section === "calendar"
                    onActivated: panel.showSection("calendar")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.primary
                opacity: 0.15
            }

            // --- CONTENIDO ---
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                OverviewSection {
                    anchors.fill: parent
                    visible: panel.section === "overview"
                    now: panelClock.date
                    weather: weatherService
                    metrics: metricsService
                    media: mediaService
                    onSectionRequested: function(name) {
                        panel.showSection(name)
                    }
                }

                MediaSection {
                    anchors.fill: parent
                    visible: panel.section === "media"
                    media: mediaService
                }

                SystemSection {
                    anchors.fill: parent
                    visible: panel.section === "system"
                    metrics: metricsService
                }

                WeatherSection {
                    anchors.fill: parent
                    visible: panel.section === "weather"
                    weather: weatherService
                    countryCode: panel.weatherCountryCode
                    city: panel.weatherCity
                    region: panel.weatherRegion
                    configPath: Quickshell.env("HOME")
                        + "/.config/dotfiles-statusbar/config.json"
                    onLocationSelected: function(latitude, longitude, label,
                            countryCode, city, region) {
                        panel.weatherLocationSelected(latitude, longitude,
                            label, countryCode, city, region)
                    }
                }

                Item {
                    anchors.fill: parent
                    visible: panel.section === "calendar"

                    CalendarPanel {
                        embedded: true
                        isOpen: panel.isOpen && panel.section === "calendar"
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: "← → cambian de sección · 1-4 accesos directos · Esc cierra"
                color: Theme.on_background
                opacity: 0.35
                font.family: Theme.fontFamily
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // --- COMPONENTES DE LAS PESTAÑAS ---
    component Tab: Rectangle {
        id: tabRoot

        property string sectionKey: ""
        property string label: ""
        property bool active: false
        signal activated()

        radius: 8
        color: tabRoot.active
            ? Theme.primary
            : (tabMouse.containsMouse
                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.10)
                : "transparent")
        border.width: 1
        border.color: tabRoot.active
            ? Theme.primary
            : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        Text {
            anchors.centerIn: parent
            text: tabRoot.label
            color: tabRoot.active ? Theme.background : Theme.primary
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: tabRoot.active
        }

        MouseArea {
            id: tabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tabRoot.activated()
        }
    }

    component IconTab: Rectangle {
        id: iconRoot

        property bool active: false
        signal activated()

        radius: 8
        color: iconRoot.active
            ? Theme.primary
            : (iconMouse.containsMouse
                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.10)
                : "transparent")
        border.width: 1
        border.color: iconRoot.active
            ? Theme.primary
            : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)

        Accessible.name: "Calendario"

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        CalendarIcon {
            anchors.centerIn: parent
            width: 18
            height: 18
            color: iconRoot.active ? Theme.background : Theme.primary
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: iconRoot.activated()
        }
    }
}
