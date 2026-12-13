import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.CustomTheme

// Selector de paleta del escritorio.
//
//   Adaptativa -> se calcula desde el fondo actual (imagen o vídeo).
//   Gris       -> monocromo oscuro.
//   Negra      -> fondo casi negro con acentos discretos.
//   Negro puro -> fondo #000000 para pantallas OLED.
//
// La elección la guarda dotfiles-palette en settings/theme-palette y se
// conserva entre reinicios. Mientras una paleta fija esté activa,
// dotfiles-wallpaper deja de recalcular el tema al cambiar el fondo.
PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    implicitWidth: 520
    implicitHeight: content.implicitHeight + 32

    anchors {
        top: true
        left: true
    }
    margins.top: root.isOpen ? 56 : -(root.implicitHeight + 40)
    margins.left: root.screen
        ? Math.max(0, (root.screen.width - root.implicitWidth) / 2)
        : 0

    property bool isOpen: false
    property string currentMode: "adaptive"
    property string pendingMode: ""
    property string errorText: ""
    property int focusIndex: 0
    property var order: ["adaptive", "gris", "negra", "pureblack"]

    readonly property string paletteScript: Quickshell.env("HOME")
        + "/.config/dotfiles/scripts/dotfiles-palette"

    // Muestras de cada paleta para la vista previa. Los valores de Gris y
    // Negra son los que genera matugen con su tono base; la adaptativa usa los
    // colores cargados ahora mismo en Theme.
    readonly property var previews: ({
        adaptive: {
            background: Theme.surface_container_lowest,
            surface: Theme.surface_container_high,
            accent: Theme.primary,
            text: Theme.on_background
        },
        gris: {
            background: "#262626",
            surface: "#3f3f3f",
            accent: "#ffffff",
            text: "#e4e4e4"
        },
        negra: {
            background: "#111111",
            surface: "#2d2d2d",
            accent: "#ffffff",
            text: "#e2e2e2"
        },
        pureblack: {
            background: "#000000",
            surface: "#141414",
            accent: "#ffffff",
            text: "#dfdfdf"
        }
    })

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
        let index = root.order.indexOf(root.currentMode)
        root.focusIndex = index >= 0 ? index : 0
        panelBg.forceActiveFocus()
    }

    IpcHandler {
        target: "palette"
        function toggle(): void { root.isOpen = !root.isOpen }
        function open(): void { root.isOpen = true }
        function close(): void { root.isOpen = false }
        function isOpen(): bool { return root.isOpen }
        function mode(): string { return root.currentMode }
        function setMode(mode: string): void {
            root.select(mode)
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

    Process {
        id: applyProc
        running: false

        onExited: function(code) {
            let mode = root.pendingMode
            root.pendingMode = ""
            if (code === 0) {
                if (mode !== "")
                    root.currentMode = mode
                root.isOpen = false
            } else {
                root.errorText = "No se pudo aplicar la paleta. Revisa que matugen"
                    + " esté instalado y vuelve a intentarlo."
            }
        }
    }

    function syncMode(text): void {
        let value = String(text || "").trim()
        if (value === "gris" || value === "negra"
                || value === "pureblack" || value === "adaptive")
            root.currentMode = value
    }

    function labelFor(mode): string {
        if (mode === "gris")
            return "Gris"
        if (mode === "negra")
            return "Negra"
        if (mode === "pureblack")
            return "Negro puro"
        return "Adaptativa"
    }

    function descriptionFor(mode): string {
        if (mode === "gris")
            return "Monocromo oscuro"
        if (mode === "negra")
            return "Fondo casi negro"
        if (mode === "pureblack")
            return "OLED, #000000"
        return "Desde el fondo"
    }

    function select(mode): void {
        if (applyProc.running)
            return
        if (root.order.indexOf(mode) === -1) {
            root.errorText = "Paleta desconocida: " + mode
            return
        }
        // Tras un error se permite reintentar la misma paleta; cerrando sin
        // aplicar no habría forma de recuperarse desde el selector.
        if (mode === root.currentMode && root.errorText === "") {
            root.isOpen = false
            return
        }

        root.pendingMode = mode
        root.errorText = ""
        applyProc.command = ["bash", root.paletteScript, mode]
        applyProc.running = true
    }

    Item {
        id: panelBg
        anchors.fill: parent
        focus: true

        Keys.onLeftPressed: {
            if (applyProc.running)
                return
            root.focusIndex = (root.focusIndex + root.order.length - 1)
                % root.order.length
        }
        Keys.onRightPressed: {
            if (applyProc.running)
                return
            root.focusIndex = (root.focusIndex + 1) % root.order.length
        }
        Keys.onReturnPressed: root.select(root.order[root.focusIndex])
        Keys.onEnterPressed: root.select(root.order[root.focusIndex])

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
                spacing: 12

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
                            text: "Se guarda entre reinicios"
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
                        model: root.order

                        delegate: Rectangle {
                            id: card

                            required property string modelData
                            required property int index

                            readonly property bool selected:
                                root.currentMode === card.modelData
                            readonly property bool focused:
                                root.focusIndex === card.index
                            readonly property var preview:
                                root.previews[card.modelData]
                                || root.previews.adaptive

                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 12
                            color: Theme.surface_container_lowest
                            opacity: applyProc.running ? 0.6 : 1

                            border.width: (card.selected || card.focused) ? 2 : 1
                            border.color: card.selected
                                ? Theme.primary
                                : (card.focused
                                    ? Qt.rgba(Theme.primary.r, Theme.primary.g,
                                        Theme.primary.b, 0.75)
                                    : Qt.rgba(Theme.outline.r, Theme.outline.g,
                                        Theme.outline.b, 0.35))

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 7

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    radius: 8
                                    color: card.preview.background
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 6
                                        height: 16
                                        radius: 4
                                        color: card.preview.surface

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 5
                                            width: 22
                                            height: 4
                                            radius: 2
                                            color: card.preview.accent
                                        }

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.rightMargin: 5
                                            width: 12
                                            height: 4
                                            radius: 2
                                            color: card.preview.text
                                            opacity: 0.5
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: 6
                                        width: 34
                                        height: 5
                                        radius: 2.5
                                        color: card.preview.accent
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.leftMargin: 6
                                        anchors.topMargin: 16
                                        width: 52
                                        height: 4
                                        radius: 2
                                        color: card.preview.text
                                        opacity: 0.65
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.labelFor(card.modelData)
                                    color: Theme.on_background
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: card.selected
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.descriptionFor(card.modelData)
                                    color: card.selected ? Theme.primary
                                        : Theme.on_background
                                    opacity: card.selected ? 0.95 : 0.5
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !applyProc.running
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.focusIndex = card.index
                                onClicked: root.select(card.modelData)
                            }

                            Text {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
                                visible: card.selected
                                text: "●"
                                color: Theme.primary
                                font.pixelSize: 12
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
                                    + root.labelFor(root.pendingMode)
                                    + "…"
                                : (root.currentMode === "adaptive"
                                    ? "Sigue el color del fondo"
                                    : "La paleta no cambia con el fondo"))
                        color: root.errorText !== ""
                            ? Theme.error : Theme.on_background
                        opacity: root.errorText !== "" ? 0.95 : 0.5
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        text: "← → · Enter · Esc"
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
