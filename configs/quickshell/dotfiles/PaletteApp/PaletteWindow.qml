import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.CustomTheme

// Selector de paleta del escritorio.
//
// Solo hay dos modos:
//   adaptive -> paleta automática calculada desde el fondo actual.
//   solid    -> paleta manual generada desde un color base.
//
// En «Color sólido» se muestra una cuadrícula de colores habituales. Al
// elegir uno, dotfiles-palette genera una paleta completa con matugen a partir
// de ese color (negro y gris usan un esquema monocromo).
//
// La elección se guarda en settings/theme-palette y el color base en
// settings/theme-color. Mientras el modo sólido esté activo,
// dotfiles-wallpaper deja de recalcular el tema al cambiar el fondo.
PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    implicitWidth: 560
    implicitHeight: content.implicitHeight + 32

    // Altura reservada por la barra de estado de Quickshell. El selector se
    // coloca debajo de ella, con un pequeño margen de separación.
    readonly property int statusBarReservedHeight: 72
    readonly property int statusBarGap: 8

    anchors {
        top: true
        left: true
    }
    margins.top: root.isOpen
        ? root.statusBarReservedHeight + root.statusBarGap
        : -(root.implicitHeight + 40)
    margins.left: root.screen
        ? Math.max(0, (root.screen.width - root.implicitWidth) / 2)
        : 0

    property bool isOpen: false
    property string currentMode: "adaptive"
    property string currentColor: "#e53935"
    property string pendingMode: ""
    property string pendingColor: ""
    property string errorText: ""

    // Foco del selector: arriba se elige el modo; en «Color sólido» se baja
    // a la cuadrícula y las flechas recorren los colores.
    property int topIndex: 0
    property bool browsingSolid: false
    property int solidIndex: 0
    readonly property int colorColumns: 7

    // Colores habituales. Se usa el nombre solo para la interfaz; el color
    // real que recibe dotfiles-palette es siempre el hex.
    readonly property var solidColors: [
        { name: "Rojo", hex: "#e53935" },
        { name: "Coral", hex: "#ff7043" },
        { name: "Naranja", hex: "#fb8c00" },
        { name: "Ámbar", hex: "#ffb300" },
        { name: "Amarillo", hex: "#fdd835" },
        { name: "Lima", hex: "#c0ca33" },
        { name: "Verde", hex: "#43a047" },
        { name: "Esmeralda", hex: "#00a86b" },
        { name: "Turquesa", hex: "#00acc1" },
        { name: "Cian", hex: "#00bcd4" },
        { name: "Azul", hex: "#1e88e5" },
        { name: "Índigo", hex: "#3949ab" },
        { name: "Violeta", hex: "#8e24aa" },
        { name: "Púrpura", hex: "#ab47bc" },
        { name: "Rosa", hex: "#ec407a" },
        { name: "Magenta", hex: "#d81b60" },
        { name: "Marrón", hex: "#795548" },
        { name: "Gris", hex: "#757575" },
        { name: "Negro", hex: "#000000" }
    ]

    // Instantánea de la última paleta generada en modo Adaptativa. Se usa
    // únicamente como vista previa de la tarjeta superior.
    property var adaptivePreview: ({
        background: "#0e1514",
        surface: "#252b2a",
        accent: "#81d5cd",
        text: "#dde4e2"
    })

    readonly property string paletteScript: Quickshell.env("HOME")
        + "/.config/dotfiles/scripts/dotfiles-palette"

    visible: isOpen || slideAnim.running

    Behavior on margins.top {
        NumberAnimation {
            id: slideAnim
            duration: 220
            easing.type: Easing.OutQuint
        }
    }

    HyprlandFocusGrab {
        windows: [root]
        active: root.isOpen
        onCleared: {
            if (root.isOpen)
                root.isOpen = false
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.isOpen)
                root.isOpen = false
        }
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        root.errorText = ""
        root.pendingMode = ""
        root.focusCurrentMode()
        panelBg.forceActiveFocus()
    }

    IpcHandler {
        target: "palette"
        function toggle(): void { root.isOpen = !root.isOpen }
        function open(): void { root.isOpen = true }
        function close(): void { root.isOpen = false }
        function isOpen(): bool { return root.isOpen }
        function mode(): string { return root.currentMode }
        function color(): string { return root.currentColor }
        function setMode(mode: string): void {
            root.select(mode)
        }
        function setColor(hex: string): void {
            root.selectColor(hex)
        }
    }

    // La elección se lee del archivo que escribe dotfiles-palette. watchChanges
    // mantiene el estado correcto aunque la paleta se cambie desde otro sitio.
    FileView {
        id: modeFile
        path: Qt.url(Quickshell.env("HOME") + "/.config/dotfiles/settings/theme-palette")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onLoaded: root.syncMode(this.text())
        onFileChanged: this.reload()
        onLoadFailed: root.syncMode("")
    }

    // Color base de la paleta sólida actual.
    FileView {
        id: colorFile
        path: Qt.url(Quickshell.env("HOME") + "/.config/dotfiles/settings/theme-color")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onLoaded: root.syncColor(this.text())
        onFileChanged: this.reload()
        onLoadFailed: root.syncColor("")
    }

    // Instantánea de la paleta adaptativa. Se usa solo para la vista previa de
    // la tarjeta Adaptativa; no se ofrece como opción de color sólido.
    FileView {
        id: adaptiveFile
        path: Qt.url(Quickshell.env("HOME")
            + "/.config/dotfiles/colors/adaptive-palette.json")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onLoaded: root.updateAdaptivePreview(this.text())
        onFileChanged: this.reload()
    }

    Process {
        id: applyProc
        running: false

        onExited: function(code) {
            let mode = root.pendingMode
            let color = root.pendingColor
            root.pendingMode = ""
            root.pendingColor = ""
            if (code === 0) {
                if (mode !== "")
                    root.currentMode = mode
                if (color !== "")
                    root.currentColor = color
                root.focusCurrentMode()
                root.isOpen = false
            } else {
                root.errorText = "No se pudo aplicar la paleta. Revisa que matugen"
                    + " esté instalado y vuelve a intentarlo."
            }
        }
    }

    function syncMode(text): void {
        let value = String(text || "").trim()
        if (value === "adaptive") {
            root.currentMode = "adaptive"
            return
        }
        // Los modos fijos antiguos también se muestran como color sólido. En
        // cuanto el usuario elija un color, el archivo se normaliza a "solid".
        if (value === "solid" || value === "fondo" || value === "gris"
                || value === "negra" || value === "pureblack")
            root.currentMode = "solid"
    }

    function syncColor(text): void {
        let value = String(text || "").trim().toLowerCase()
        if (!/^#[0-9a-f]{6}$/.test(value))
            return
        root.currentColor = value
        // La posición de la cuadrícula no se restaura desde el último color:
        // cada apertura de Color sólido empieza en el primer color.
    }

    function colorIndex(hex): int {
        let value = String(hex || "").toLowerCase()
        for (let i = 0; i < root.solidColors.length; i++) {
            if (root.solidColors[i].hex === value)
                return i
        }
        return -1
    }

    function colorAt(index): var {
        if (root.solidColors.length === 0)
            return ({ name: "Rojo", hex: "#e53935" })
        let safe = ((index % root.solidColors.length)
            + root.solidColors.length) % root.solidColors.length
        return root.solidColors[safe]
    }

    function colorName(hex): string {
        let index = root.colorIndex(hex)
        return index >= 0 ? root.solidColors[index].name : String(hex)
    }

    function isLightColor(hex): bool {
        let value = String(hex || "").replace("#", "")
        if (value.length !== 6)
            return false
        let r = parseInt(value.substring(0, 2), 16)
        let g = parseInt(value.substring(2, 4), 16)
        let b = parseInt(value.substring(4, 6), 16)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 150
    }

    function previewForColor(hex): var {
        let base = String(hex || "#e53935")
        let accent = base === "#000000" ? "#ffffff" : base
        return {
            background: Qt.darker(base, 3.4),
            surface: Qt.darker(base, 1.8),
            accent: accent,
            text: "#ffffff"
        }
    }

    function focusCurrentMode(): void {
        // La cuadrícula de colores siempre empieza en el primer color: no se
        // restaura la posición del último color elegido. Al abrir el selector
        // solo se enfoca la tarjeta del modo activo, sin desplegar los colores.
        root.solidIndex = 0
        root.topIndex = root.currentMode === "adaptive" ? 0 : 1
        root.browsingSolid = false
    }

    function updateAdaptivePreview(text): void {
        try {
            let data = JSON.parse(String(text || ""))
            if (!data.background || !data.primary)
                return
            root.adaptivePreview = {
                background: data.surface_container_lowest || data.background,
                surface: data.surface_container_high
                    || data.surface_container || data.surface,
                accent: data.primary,
                text: data.on_background || data.on_surface
            }
        } catch (e) {
            // Si el archivo aún no existe o está a medio escribir se conserva
            // la vista previa anterior.
        }
    }

    function moveMode(delta): void {
        if (root.browsingSolid || applyProc.running)
            return
        root.topIndex = (root.topIndex + delta + 2) % 2
        // Enfocar «Color sólido» no despliega la cuadrícula. Para abrirla hay
        // que pulsar la flecha abajo estando sobre esa tarjeta.
    }

    function moveSolid(delta): void {
        if (applyProc.running || root.solidColors.length === 0)
            return
        root.solidIndex = (root.solidIndex + delta + root.solidColors.length)
            % root.solidColors.length
    }

    function moveSolidVertical(delta): void {
        if (applyProc.running || root.solidColors.length === 0)
            return
        let next = root.solidIndex + delta * root.colorColumns
        if (next >= 0 && next < root.solidColors.length) {
            root.solidIndex = next
            return
        }
        // Subir desde la primera fila vuelve a las dos tarjetas de modo.
        if (delta < 0) {
            root.browsingSolid = false
            root.topIndex = 1
        }
    }

    function confirmSelection(): void {
        if (root.browsingSolid) {
            root.selectColor(root.colorAt(root.solidIndex).hex)
            return
        }
        if (root.topIndex === 0) {
            root.select("adaptive")
            return
        }
        // «Color sólido» solo se despliega con la flecha abajo.
    }

    function select(mode): void {
        if (applyProc.running)
            return
        if (mode === "adaptive") {
            if (root.currentMode === "adaptive" && root.errorText === "") {
                root.isOpen = false
                return
            }
            root.pendingMode = "adaptive"
            root.pendingColor = ""
            root.errorText = ""
            applyProc.command = ["bash", root.paletteScript, "adaptive"]
            applyProc.running = true
            return
        }
        if (mode === "solid") {
            root.selectColor(root.currentColor)
            return
        }
        root.errorText = "Paleta desconocida: " + mode
    }

    function selectColor(hex): void {
        if (applyProc.running)
            return
        let value = String(hex || "").toLowerCase()
        if (!/^#[0-9a-f]{6}$/.test(value)) {
            root.errorText = "Color no válido: " + hex
            return
        }
        if (root.currentMode === "solid" && value === root.currentColor
                && root.errorText === "") {
            root.isOpen = false
            return
        }

        root.pendingMode = "solid"
        root.pendingColor = value
        root.errorText = ""
        applyProc.command = ["bash", root.paletteScript, "solid", value]
        applyProc.running = true
    }

    Item {
        id: panelBg
        anchors.fill: parent
        focus: true

        Keys.onLeftPressed: {
            if (root.browsingSolid)
                root.moveSolid(-1)
            else
                root.moveMode(-1)
        }
        Keys.onRightPressed: {
            if (root.browsingSolid)
                root.moveSolid(1)
            else
                root.moveMode(1)
        }
        Keys.onUpPressed: {
            if (root.browsingSolid)
                root.moveSolidVertical(-1)
        }
        Keys.onDownPressed: {
            if (root.browsingSolid) {
                root.moveSolidVertical(1)
            } else if (root.topIndex === 1) {
                // Abrir la sección de colores siempre desde el primero.
                root.solidIndex = 0
                root.browsingSolid = true
            }
        }
        Keys.onReturnPressed: root.confirmSelection()
        Keys.onEnterPressed: root.confirmSelection()

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: Theme.surface_container_low
            border.width: 1
            border.color: Qt.rgba(Theme.primary.r, Theme.primary.g,
                Theme.primary.b, 0.42)

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: "Paleta del escritorio"
                            color: Theme.on_background
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            font.bold: true
                        }

                        Text {
                            text: root.browsingSolid
                                ? "Elige un color base; se genera su paleta"
                                : "Elige Adaptativa o Color sólido"
                            color: Theme.on_background
                            opacity: 0.5
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Text {
                        text: "Super+P"
                        color: Theme.on_background
                        opacity: 0.45
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Repeater {
                        model: ["adaptive", "solid"]

                        delegate: Rectangle {
                            id: topCard

                            required property string modelData
                            required property int index

                            readonly property bool solid: topCard.modelData === "solid"
                            readonly property bool active: topCard.solid
                                ? root.currentMode !== "adaptive"
                                : root.currentMode === "adaptive"
                            readonly property bool focused: !root.browsingSolid
                                && root.topIndex === topCard.index
                            readonly property var preview: topCard.solid
                                ? root.previewForColor(root.browsingSolid
                                    ? root.colorAt(root.solidIndex).hex
                                    : root.currentColor)
                                : root.adaptivePreview

                            Layout.fillWidth: true
                            Layout.preferredHeight: 82
                            radius: 12
                            color: topCard.active
                                ? Theme.surface_container_high
                                : Theme.surface_container_lowest
                            opacity: applyProc.running ? 0.6 : 1

                            border.width: (topCard.active || topCard.focused) ? 2 : 1
                            border.color: topCard.active
                                ? Theme.primary
                                : (topCard.focused
                                    ? Qt.rgba(Theme.primary.r, Theme.primary.g,
                                        Theme.primary.b, 0.75)
                                    : Qt.rgba(Theme.outline.r, Theme.outline.g,
                                        Theme.outline.b, 0.35))

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 9
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 66
                                    Layout.fillHeight: true
                                    radius: 7
                                    color: topCard.preview.background
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 6
                                        height: 16
                                        radius: 4
                                        color: topCard.preview.surface

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 5
                                            width: 22
                                            height: 4
                                            radius: 2
                                            color: topCard.preview.accent
                                        }

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.rightMargin: 5
                                            width: 12
                                            height: 4
                                            radius: 2
                                            color: topCard.preview.text
                                            opacity: 0.5
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: 6
                                        width: 30
                                        height: 5
                                        radius: 2.5
                                        color: topCard.preview.accent
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.leftMargin: 6
                                        anchors.topMargin: 16
                                        width: 42
                                        height: 4
                                        radius: 2
                                        color: topCard.preview.text
                                        opacity: 0.65
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: topCard.solid
                                            ? "Color sólido"
                                            : "Adaptativa"
                                        color: Theme.on_background
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.bold: topCard.active
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: topCard.solid
                                            ? "Elige un color base"
                                            : "Automática según el fondo"
                                        color: topCard.active ? Theme.primary
                                            : Theme.on_background
                                        opacity: topCard.active ? 0.95 : 0.5
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    Layout.preferredWidth: 12
                                    text: topCard.active ? "●" : ""
                                    color: Theme.primary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !applyProc.running
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    root.topIndex = topCard.index
                                    root.browsingSolid = false
                                }
                                onClicked: {
                                    if (topCard.solid) {
                                        // Enfocar la tarjeta no despliega la
                                        // cuadrícula; se abre con ↓.
                                        root.topIndex = 1
                                        root.browsingSolid = false
                                        root.solidIndex = 0
                                    } else {
                                        root.topIndex = 0
                                        root.browsingSolid = false
                                        root.select("adaptive")
                                    }
                                }
                            }
                        }
                    }
                }

                // Cuadrícula de colores base. Cada opción genera una paleta
                // completa con matugen; no se guardan paletas predefinidas.
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 7
                    visible: root.browsingSolid

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: "Color base"
                            color: Theme.on_background
                            opacity: 0.75
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Text {
                            text: root.browsingSolid
                                ? root.colorAt(root.solidIndex).name
                                    + " · " + root.colorAt(root.solidIndex).hex
                                : root.colorName(root.currentColor)
                                    + " · " + root.currentColor
                            color: Theme.primary
                            opacity: 0.9
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    GridLayout {
                        Layout.alignment: Qt.AlignHCenter
                        columns: root.colorColumns
                        columnSpacing: 6
                        rowSpacing: 6

                        Repeater {
                            model: root.solidColors

                            delegate: Item {
                                id: colorCell

                                required property var modelData
                                required property int index

                                readonly property bool selected:
                                    root.currentMode === "solid"
                                    && root.currentColor === colorCell.modelData.hex
                                readonly property bool focused:
                                    root.browsingSolid
                                    && root.solidIndex === colorCell.index

                                Layout.preferredWidth: 70
                                Layout.preferredHeight: 54

                                Rectangle {
                                    id: swatch

                                    anchors.top: parent.top
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 44
                                    height: 36
                                    radius: 8
                                    color: colorCell.modelData.hex
                                    opacity: applyProc.running ? 0.6 : 1

                                    border.width: (colorCell.selected
                                        || colorCell.focused) ? 2 : 1
                                    border.color: colorCell.selected
                                        ? Theme.primary
                                        : (colorCell.focused
                                            ? Qt.rgba(Theme.primary.r,
                                                Theme.primary.g,
                                                Theme.primary.b, 0.9)
                                            : Qt.rgba(Theme.outline.r,
                                                Theme.outline.g,
                                                Theme.outline.b, 0.35))

                                    Text {
                                        anchors.centerIn: parent
                                        visible: colorCell.selected
                                        text: "✓"
                                        color: root.isLightColor(
                                            colorCell.modelData.hex)
                                            ? "#000000" : "#ffffff"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                }

                                Text {
                                    anchors.top: swatch.bottom
                                    anchors.topMargin: 3
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: colorCell.modelData.name
                                    color: colorCell.selected
                                        ? Theme.primary : Theme.on_background
                                    opacity: colorCell.selected ? 0.95 : 0.65
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 8
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 8
                                    color: "transparent"
                                    border.width: colorCell.focused ? 1 : 0
                                    border.color: Qt.rgba(Theme.primary.r,
                                        Theme.primary.g, Theme.primary.b, 0.45)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !applyProc.running
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        root.browsingSolid = true
                                        root.topIndex = 1
                                        root.solidIndex = colorCell.index
                                    }
                                    onClicked: root.selectColor(
                                        colorCell.modelData.hex)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.errorText !== ""
                            ? root.errorText
                            : (applyProc.running
                                ? "Aplicando "
                                    + (root.pendingMode === "adaptive"
                                        ? "Adaptativa"
                                        : root.colorName(root.pendingColor))
                                    + "…"
                                : (root.currentMode === "adaptive"
                                    ? "Sigue el color del fondo"
                                    : "Color sólido: "
                                        + root.colorName(root.currentColor)
                                        + " · " + root.currentColor))
                        color: root.errorText !== ""
                            ? Theme.error : Theme.on_background
                        opacity: root.errorText !== "" ? 0.95 : 0.5
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        text: root.browsingSolid
                            ? "← → ↑ ↓ colores · Enter · Esc"
                            : "← → modos · Enter · Esc"
                        color: Theme.on_background
                        opacity: 0.4
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
