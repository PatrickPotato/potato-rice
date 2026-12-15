import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland 
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.folderlistmodel
import Qt5Compat.GraphicalEffects
import QtQuick.Effects
import qs.CustomTheme

PanelWindow {
    id: root
    
    // --- WAYLAND CONFIGURATION ---
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    
    implicitWidth: 420 // 380 + 40
    color: "transparent"

    // --- POSITIONING ---
    anchors {
        left: true
        top: true
        bottom: true
    }

    margins { 
        top: 52
        bottom: 0
    }

    // --- CLICK OUTSIDE TO CLOSE ---
    HyprlandFocusGrab {
        windows: [root]
        active: root.isOpen
        onCleared: {
            if (root.isOpen) {
                root.isOpen = false
            }
        }
    }

    // --- ESCAPE KEY LISTENER ---
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.isOpen) {
                root.isOpen = false
            }
        }
    }

    // --- ANIMATION LOGIC ---
    property bool isOpen: false
    visible: isOpen || slideAnim.running
    
    margins { left: root.currentMargin }
    property real currentMargin: isOpen ? 0 : -470 

    Behavior on currentMargin {
        NumberAnimation {
            id: slideAnim
            duration: 250
            easing.type: Easing.OutQuint 
        }
    }

    // La lista siempre empieza arriba al abrir; la posición de desplazamiento
    // no se conserva entre aperturas.
    onIsOpenChanged: {
        if (isOpen)
            Qt.callLater(function() { grid.positionViewAtBeginning() })
        else
            leaveCloseTimer.stop()
    }

    // --- CERRAR AL SACAR EL PUNTERO ---
    // El panel se cierra cuando el puntero abandona su área. Mientras el
    // puntero siga sobre el borde de activación (activationHeld) se mantiene
    // abierto, para poder entrar desde ahí sin que se cierre por el camino.
    // La espera absorbe los huecos momentáneos del recorrido.
    property bool activationHeld: false
    readonly property bool pointerInside: leaveHover.hovered || activationHeld

    HoverHandler {
        id: leaveHover
    }

    Timer {
        id: leaveCloseTimer
        // Cerrar solo cuando el puntero sale del área del panel/borde.
        interval: 120
        repeat: false
        onTriggered: {
            if (root.isOpen && !leaveHover.hovered && !root.activationHeld)
                root.isOpen = false
        }
    }

    onPointerInsideChanged: {
        if (pointerInside)
            leaveCloseTimer.stop()
        else if (root.isOpen)
            leaveCloseTimer.restart()
    }

    onActivationHeldChanged: {
        if (activationHeld) leaveCloseTimer.stop()
        else if (root.isOpen && !leaveHover.hovered) leaveCloseTimer.restart()
    }

    // --- IPC HANDLER ---
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.isOpen = !root.isOpen }
        function open(): void { root.isOpen = true }   
        function close(): void { root.isOpen = false }
        function isOpen(): bool { return root.isOpen }

        // Usado por dotfiles-wallpaper al arrancar o al aplicar un vídeo desde
        // la terminal. La ruta ya viene validada como vídeo por el script.
        function restore(path): void {
            const cleaned = (path || "").trim()
            if (cleaned === "")
                return
            LiveWallpaper.restore(cleaned, true)
        }
    }

    property string defaultWallpaperFolder: Quickshell.env("HOME") + "/.config/dotfiles/wallpapers"
    property string wallpaperSettingFile: Quickshell.env("HOME") + "/.config/dotfiles/settings/wallpaper-folder"

    // Start as default in case file does not exist
    property string wallpaperFolder: defaultWallpaperFolder

    FileView {
        id: wallpaperDirSettingFileHandler
        path: Qt.url(root.wallpaperSettingFile)
        blockLoading: true
        watchChanges: true
        onFileChanged: {
            this.reload();
            const settingValue = this.text().trim()
            console.log("Wallpaper directory setting changed on disk; attempting to load directory \"" + settingValue + "\"")
            updateWallpaperFolder(settingValue)
        }
        onLoaded: {
            const settingValue = this.text().trim()
            console.log("Loading wallpaper directory \"" + settingValue + "\"")
            updateWallpaperFolder(settingValue)
        }
        onSaved: {
            const settingValue = this.text().trim()
            console.log("Wallpaper directory setting saved successfully; reloading from directory \"" + settingValue + "\"")
            updateWallpaperFolder(this.text().trim())
        }
    }

    property string defaultTransitionEffect: "simple"
    property string transitionEffectSettingFile: Quickshell.env("HOME") + "/.config/dotfiles/settings/wallpaper-transition-effect"
    property var transitionEffects: ["simple", "left", "right", "top", "bottom", "center", "any", "random", "none"]
    property string transitionEffect: defaultTransitionEffect

    FileView {
        id: transitionEffectSettingFileHandler
        path: Qt.url(root.transitionEffectSettingFile)
        blockLoading: true
        watchChanges: true
        onFileChanged: {
            this.reload();
            const settingValue = this.text().trim()
            console.log("Transition effect setting changed on disk; attempting to update to \"" + settingValue + "\"")
            updateTransitionEffect(settingValue)
        }
        onLoaded: {
            const settingValue = this.text().trim()
            console.log("Loading transition effect \"" + settingValue + "\"")
            updateTransitionEffect(settingValue)
        }
        onSaved: {
            const settingValue = this.text().trim()
            console.log("Transition effect setting saved successfully; updating to \"" + settingValue + "\"")
            updateTransitionEffect(this.text().trim())
        }
    }

    function advancedSettingsLabel(): string {
        const actionText = advancedOptions.visible ? "Hide" : "Show"
        return actionText + " Advanced Options"
    }

    function updateWallpaperFolder(dirString): void {
        root.wallpaperFolder = dirString.replace(/~|\$HOME/g, Quickshell.env("HOME"))
    }

    function updateTransitionEffect(effectString): void {
        const cleaned = effectString.trim();
        if (root.transitionEffects.indexOf(cleaned) !== -1) {
            root.transitionEffect = cleaned;
        } else {
            root.transitionEffect = "simple";
        }
    }

    // Último fondo guardado. Se conserva la imagen estática de retorno mientras
    // se reproducen vídeos; cambiar de vídeo no la reemplaza. Al volver a
    // iniciar la sesión, si la ruta guardada es un vídeo se restaura también.
    property string currentWallpaperCacheFile:
        Quickshell.env("HOME") + "/.cache/dotfiles/current_wallpaper"

    FileView {
        id: currentWallpaperCache
        path: Qt.url(root.currentWallpaperCacheFile)
        blockLoading: true
        watchChanges: true
        onLoaded: root.detectCurrentWallpaper(this.text())
        onFileChanged: {
            this.reload()
            root.detectCurrentWallpaper(this.text())
        }
    }

    // El tipo se detecta con `file` sobre el contenido, no por la extensión.
    // Así una ruta .mp3 que en realidad contiene vídeo se restaura como vídeo
    // y nunca se renombra ni se convierte en una imagen falsa.
    property string pendingMediaPath: ""
    property string probeMediaPath: ""

    Process {
        id: mediaProbe
        command: []
        property bool wasStarted: false

        stdout: StdioCollector {
            id: mediaProbeOutput
        }

        onStarted: wasStarted = true
        onExited: function(code) {
            wasStarted = false
            const path = root.probeMediaPath
            root.probeMediaPath = ""
            if (path !== "") {
                let isVideo = root.isVideoPath(path)
                if (code === 0) {
                    const mime = mediaProbeOutput.text.trim().toLowerCase()
                    if (mime.indexOf("video/") === 0)
                        isVideo = true
                    else if (mime.indexOf("image/") === 0)
                        isVideo = false
                }
                LiveWallpaper.restore(path, isVideo)
            }
            root.startMediaProbe()
        }
        onRunningChanged: {
            // QProcess no emite `exited` si el ejecutable no llega a arrancar
            // (por ejemplo, si `file` no está instalado).
            if (!running && !wasStarted && root.probeMediaPath !== "") {
                const path = root.probeMediaPath
                root.probeMediaPath = ""
                LiveWallpaper.restore(path, root.isVideoPath(path))
                root.startMediaProbe()
            }
        }
    }

    function detectCurrentWallpaper(value): void {
        const path = (value || "").trim()
        if (path === "")
            return
        if (path === root.pendingMediaPath && mediaProbe.running)
            return

        root.pendingMediaPath = path
        root.startMediaProbe()
    }

    function startMediaProbe(): void {
        if (mediaProbe.running || root.pendingMediaPath === "")
            return

        root.probeMediaPath = root.pendingMediaPath
        root.pendingMediaPath = ""
        mediaProbe.command = ["file", "--mime-type", "-b", "--", root.probeMediaPath]
        mediaProbe.running = true
    }

    // --- LIVE WALLPAPER / VÍDEO ---
    // awww aplica imágenes y GIF; para vídeo general se usa una superficie de
    // Quickshell en la capa Background con QtMultimedia (ver
    // VideoWallpaperWindow.qml). El estado compartido vive en LiveWallpaper.
    //
    // Las miniaturas se generan con ffmpeg en una caché propia, una cada vez,
    // sin tocar ni convertir los archivos originales.

    property var imageExtensions: ["jpg", "jpeg", "png", "webp", "gif"]
    property var videoExtensions: ["mp4", "webm", "mkv", "mov", "avi", "m4v", "ogv"]
    property string thumbnailDir:
        Quickshell.env("HOME") + "/.cache/quickshell/wallpaper-thumbnails"

    // path -> ruta de la miniatura ya generada
    property var thumbnails: ({})
    // clave path|mtime|size ya intentada, para no repetir ffmpeg
    property var thumbnailAttempted: ({})
    property var thumbnailQueue: []
    property bool thumbnailRunning: false
    property bool thumbnailDirReady: false
    property bool thumbnailModelReady: false
    property var thumbnailModel: null
    property string thumbnailTargetPath: ""
    property string thumbnailTargetFile: ""

    function extensionOf(path): string {
        let name = path.substring(path.lastIndexOf("/") + 1)
        let dot = name.lastIndexOf(".")
        return dot >= 0 ? name.substring(dot + 1).toLowerCase() : ""
    }

    function isVideoPath(path): bool {
        return root.videoExtensions.indexOf(root.extensionOf(path)) !== -1
    }

    function isImagePath(path): bool {
        return root.imageExtensions.indexOf(root.extensionOf(path)) !== -1
    }

    function nameFiltersFor(term): var {
        // Quita comodines para que la búsqueda sea literal y no una expresión
        // glob que pueda excluir archivos inesperadamente.
        let clean = term.replace(/[\\*?\[\]]/g, "")
        let exts = root.imageExtensions.concat(root.videoExtensions)
        let result = []
        for (let i = 0; i < exts.length; i++) {
            let ext = exts[i]
            if (clean === "") {
                result.push("*." + ext)
                result.push("*." + ext.toUpperCase())
            } else {
                result.push("*" + clean + "*." + ext)
                result.push("*" + clean + "*." + ext.toUpperCase())
            }
        }
        return result
    }

    // Convierte una ruta local en una URL de archivo segura. encodeURIComponent
    // por segmento protege espacios, #, ? y %, caracteres que de otro modo
    // QUrl interpretaría como fragmento, consulta o escape.
    function fileUrl(path): string {
        if (!path || path === "")
            return ""
        if (path.indexOf("file://") === 0)
            return path
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function hashPath(value): string {
        let hash = 5381
        for (let i = 0; i < value.length; i++)
            hash = ((hash * 33) ^ value.charCodeAt(i)) | 0
        return (hash >>> 0).toString(16)
    }

    function enqueueThumbnail(path, modified, size): void {
        if (!path || !root.isVideoPath(path))
            return

        let key = path + "|" + modified + "|" + size
        if (root.thumbnailAttempted[key])
            return

        let attempted = root.thumbnailAttempted
        attempted[key] = true
        root.thumbnailAttempted = attempted

        root.thumbnailQueue = root.thumbnailQueue.concat([{
            path: path,
            key: key,
            file: root.thumbnailDir + "/" + root.hashPath(key) + ".jpg"
        }])
        root.startNextThumbnail()
    }

    function queueThumbnails(): void {
        // El modelo se guarda en una propiedad cuando termina de crearse: así
        // esta función no depende de resolver su id desde otro ámbito y puede
        // invocarse con seguridad antes de que exista.
        if (!root.thumbnailModelReady || !root.thumbnailModel)
            return
        if (root.thumbnailModel.status !== FolderListModel.Ready)
            return

        for (let i = 0; i < root.thumbnailModel.count; i++) {
            root.enqueueThumbnail(
                root.thumbnailModel.get(i, "filePath"),
                root.thumbnailModel.get(i, "fileModified"),
                root.thumbnailModel.get(i, "fileSize"))
        }
    }

    function startNextThumbnail(): void {
        if (!root.thumbnailDirReady || root.thumbnailRunning
                || root.thumbnailQueue.length === 0)
            return

        let job = root.thumbnailQueue[0]
        root.thumbnailQueue = root.thumbnailQueue.slice(1)
        root.thumbnailTargetPath = job.path
        root.thumbnailTargetFile = job.file
        root.thumbnailRunning = true
        thumbTimeout.restart()

        // argv directo: las rutas con espacios o comillas llegan intactas a
        // ffmpeg, sin pasar por un shell.
        thumbProc.command = [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-ss", "0", "-i", job.path,
            "-frames:v", "1", "-vf", "scale=320:-2", "-q:v", "4", job.file
        ]
        thumbProc.running = true
    }

    function finishThumbnail(code): void {
        if (!root.thumbnailRunning)
            return
        root.thumbnailRunning = false
        thumbTimeout.stop()

        if (code === 0) {
            // Objeto nuevo: así las vinculaciones que leen thumbnails[path] se
            // reevalúan aunque la ruta sea la misma.
            let map = Object.assign({}, root.thumbnails)
            map[root.thumbnailTargetPath] = root.thumbnailTargetFile
            root.thumbnails = map
        } else {
            console.warn("Fondo: no se pudo generar la miniatura de "
                + root.thumbnailTargetPath + " (¿ffmpeg instalado?)")
        }
        root.startNextThumbnail()
    }

    function applyImage(path): void {
        if (!path || path === "")
            return
        // Esta pasa a ser la imagen de retorno para futuros cambios de vídeo.
        LiveWallpaper.rememberImage(path)
        // Al volver a una imagen se detiene el vídeo para que awww quede visible.
        LiveWallpaper.stop()

        let scriptPath = Quickshell.env("HOME")
            + "/.config/dotfiles/scripts/dotfiles-wallpaper"
        let args = ["bash", scriptPath, path]

        if (advancedOptions.visible) {
            let model = outputMonitorSelector.model
            let output = (model && model[outputMonitorSelector.currentIndex])
                ? model[outputMonitorSelector.currentIndex] : null
            if (output && output.isSingleOutput)
                args.push("--monitor", output.name)
            args.push("--crop-gravity", wallpaperPositioningSelector.currentText)
            if (!shouldUpdateTheming.checked)
                args.push("--skip-theming")
        }

        // Sin shell: cada argumento viaja tal cual, incluidas las rutas con
        // espacios o caracteres especiales.
        Quickshell.execDetached(args)
    }

    function applyVideo(path): void {
        if (!path || path === "")
            return

        // La transición es automática: LiveWallpaper detiene el vídeo actual,
        // espera a que se cierre su superficie (dejando visible la imagen de
        // retorno) y solo después arranca el vídeo seleccionado.
        LiveWallpaper.play(path)

        // La paleta se extrae de un fotograma del vídeo con ffmpeg dentro de
        // dotfiles-wallpaper --video. Es el mismo flujo de matugen y recargas
        // que usa una imagen, sin tocar awww.
        let scriptPath = Quickshell.env("HOME")
            + "/.config/dotfiles/scripts/dotfiles-wallpaper"
        let args = ["bash", scriptPath, path, "--video"]
        if (advancedOptions.visible && !shouldUpdateTheming.checked)
            args.push("--skip-theming")

        Quickshell.execDetached(args)
    }

    // Se arranca en Component.onCompleted (más abajo) para que el modelo de la
    // carpeta ya exista cuando termina y se encolan las miniaturas.
    Process {
        id: ensureThumbnailDir
        command: ["mkdir", "-p", root.thumbnailDir]
        onExited: function(code) {
            if (code === 0) {
                root.thumbnailDirReady = true
                root.queueThumbnails()
                root.startNextThumbnail()
            } else {
                console.warn("Fondo: no se pudo crear la caché de miniaturas.")
            }
        }
    }

    Component.onCompleted: ensureThumbnailDir.running = true

    Timer {
        id: thumbTimeout
        interval: 15000
        onTriggered: {
            if (!root.thumbnailRunning)
                return
            if (thumbProc.running)
                thumbProc.running = false
            console.warn("Fondo: ffmpeg tardó demasiado en generar la miniatura de "
                + root.thumbnailTargetPath)
            root.finishThumbnail(-1)
        }
    }

    Process {
        id: thumbProc
        command: []
        // QProcess no emite `exited` si el ejecutable no llega a arrancar
        // (por ejemplo, si ffmpeg no está instalado). `started` distingue ese
        // caso para no dejar la cola de miniaturas bloqueada para siempre.
        property bool wasStarted: false

        stderr: StdioCollector {}

        onStarted: wasStarted = true
        onExited: function(code) {
            wasStarted = false
            root.finishThumbnail(code)
        }
        onRunningChanged: {
            if (!running && !wasStarted && root.thumbnailRunning)
                root.finishThumbnail(-1)
        }
    }

    // --- REUSABLE COMPONENTS ---
    component DotfilesMenuItem: MenuItem {
        id: control
        contentItem: Text {
            text: control.text
            font.family: Theme.fontFamily
            font.pixelSize: 14
            color: control.highlighted ? Theme.background : Theme.primary 
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            implicitWidth: 200
            implicitHeight: 36
            color: control.highlighted ? Theme.primary : "transparent"
            radius: 4
        }
    }


    component SettingsWheel: Button {
        implicitWidth: 28
        implicitHeight: 28
        background: Rectangle { color: "transparent" }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                source: "../shared/icons/settings.svg"
                width: 18
                height: 18
                sourceSize.width: 18
                sourceSize.height: 18
                fillMode: Image.PreserveAspectFit
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: Theme.primary
                }
            }
        }
    }

    component DotfilesComboBox: ComboBox {
        id: dotfilesComboBox
        delegate: ItemDelegate {
            id: itemDelegate
            width: dotfilesComboBox.width
            contentItem: Text {
                text: dotfilesComboBox.textRole ? (modelData[dotfilesComboBox.textRole] ?? "") : modelData
                color: itemDelegate.highlighted ? Theme.background : Theme.primary
                font.family: Theme.fontFamily
                font.pixelSize: 14
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
            background: Rectangle {
                color: itemDelegate.highlighted ? Theme.primary : "transparent"
                radius: 4
            }
            highlighted: dotfilesComboBox.highlightedIndex === index
        }
        contentItem: Text {
            leftPadding: 12
            rightPadding: dotfilesComboBox.indicator.width + 12
            text: dotfilesComboBox.displayText
            font.family: Theme.fontFamily
            font.pixelSize: 14
            color: Theme.primary
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        indicator: Canvas {
            id: canvas
            x: dotfilesComboBox.width - width - 12
            y: (dotfilesComboBox.height - height) / 2
            width: 12
            height: 8
            contextType: "2d"

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset();
                ctx.moveTo(0, 0);
                ctx.lineTo(width, 0);
                ctx.lineTo(width / 2, height);
                ctx.closePath();
                ctx.fillStyle = Theme.primary;
                ctx.fill();
            }

            Connections {
                target: Theme
                function onPrimaryChanged() { canvas.requestPaint(); }
            }
        }
        background: Rectangle {
            implicitHeight: 36
            color: Theme.background
            border.color: Theme.primary
            border.width: 1
            radius: 10
        }
        popup: Popup {
            y: dotfilesComboBox.height + 2
            width: dotfilesComboBox.width
            implicitHeight: contentItem.contentHeight > 250 ? 250 : contentItem.contentHeight
            padding: 4

            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: dotfilesComboBox.popup.visible ? dotfilesComboBox.delegateModel : null
                currentIndex: dotfilesComboBox.highlightedIndex

                ScrollIndicator.vertical: ScrollIndicator { }
            }
            background: Rectangle {
                color: Theme.background
                border.color: Theme.primary
                border.width: 1
                radius: 8
            }
        }
    }

    component DotfilesCheckBox : CheckBox {
        id: dotfilesCheckBox
        spacing: 10
        indicator: Rectangle {
            implicitWidth: 18
            implicitHeight: 18
            x: dotfilesCheckBox.leftPadding
            y: (dotfilesCheckBox.height - height) / 2
            radius: 4
            border.color: Theme.primary
            border.width: 1
            color: "transparent"
            Rectangle {
                width: 8
                height: 8
                anchors.centerIn: parent
                color: Theme.primary
                visible: dotfilesCheckBox.checked
            }
        }
        contentItem: Text {
            text: dotfilesCheckBox.text
            font.family: Theme.fontFamily
            color: Theme.primary
            font.pixelSize: 14
            verticalAlignment: Text.AlignVCenter
            leftPadding: dotfilesCheckBox.indicator.width + dotfilesCheckBox.spacing
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 20

        RectangularShadow {
            id: shadow
            anchors.fill: mainBgRect
            radius: mainBgRect.radius
            blur: 15
            color: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, 0.4)
        }

        Rectangle {
            id: mainBgRect
            anchors.fill: parent
            radius: 10
            opacity: 0.95
            clip: true

            // Gradient border (outer)
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.primary }
                GradientStop { position: 1.0; color: Theme.on_primary }
            }

            // Background fill (inner), inset by the border thickness
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: parent.radius - anchors.margins
                color: Theme.background
            }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 15
            spacing: 15

            // --- HEADER CONTROLS (Search & Settings) ---
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 5
                spacing: 10

                // Search Input
                TextField {
                    id: searchInput
                    placeholderText: "Buscar fondo"
                    color: Theme.primary
                    font.pixelSize: 14
                    padding:8
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignHCenter
                    
                    // opacity: activeFocus || text.length > 0 ? 1.0 : 0.7
                    
                    background: Rectangle {
                        anchors.fill: parent
                        color: Theme.background
                        radius: 10
                        border.color: Theme.primary
                        border.width: 1
                    }
                }

                // Settings Wheel & Menu
                SettingsWheel {
                    onClicked: wallpaperMenu.open()
                    
                    Menu {
                        id: wallpaperMenu
                        y: parent.height
                        x: parent.width - implicitWidth
                        
                        implicitWidth: 220
                        padding: 8
                        
                        background: Rectangle { 
                            color: Theme.background 
                            border.color: Theme.primary 
                            border.width: 1 
                            radius: 8 
                        }
                        
                        DotfilesMenuItem { 
                            text: "Fondo aleatorio"
                            onClicked: {
                                root.isOpen = false
                                Quickshell.execDetached([
                                    "bash",
                                    Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-wallpaper",
                                    "--random"
                                ])
                            } 
                        }
                        
                        DotfilesMenuItem { 
                            text: "Efectos de fondo"
                            onClicked: {
                                root.isOpen = false
                                Quickshell.execDetached([
                                    "bash",
                                    Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-wallpaper-effects"
                                ])
                            } 
                        }

                        DotfilesMenuItem { 
                            text: "Vaciar caché de fondos"
                            onClicked: {
                                root.isOpen = false
                                Quickshell.execDetached([
                                    "bash",
                                    Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-clear-wallpaper-cache"
                                ])
                            } 
                        }

                        DotfilesMenuItem { 
                            text: "Recargar imágenes"
                            onClicked: {
                                folderLoader.running = true;
                            } 
                        }

                        DotfilesMenuItem {
                            text: advancedSettingsLabel()
                            onClicked: {
                                advancedOptions.visible = !advancedOptions.visible
                                if (!advancedOptions.visible) {
                                    outputMonitorSelector.currentIndex = 0
                                    wallpaperPositioningSelector.currentIndex = 0
                                    shouldUpdateTheming.checked = true
                                }
                            }
                        }
                    }
                }
            }

            // --- ADVANCED OPTIONS ---
            ColumnLayout {
                id: advancedOptions
                Layout.fillWidth: true
                Layout.topMargin: 5
                spacing: 10
                visible: false

                // --- WALLPAPER DIRECTORY SETTING ---
                ColumnLayout {
                    Layout.fillWidth: true
                    Label {
                        id: wallpaperDirInputLabel
                        color: Theme.primary
                        font.family: Theme.fontFamily

                        text: "Carpeta de fondos"

                        Accessible.name: text
                        Accessible.role: Accessible.StaticText
                    }

                    TextField {
                        id: wallpaperDirInput
                        color: Theme.primary
                        font.pixelSize: 14
                        padding: 8
                        Layout.fillWidth: true
                        horizontalAlignment: TextInput.AlignHCenter

                        Accessible.name: wallpaperDirInputLabel.text
                        Accessible.description: qsTr("Introduce la ruta completa de tu carpeta de fondos")
                        Accessible.role: Accessible.EditableText

                        placeholderText: "Especificar carpeta de fondos"
                        text: wallpaperDirSettingFileHandler.text().trim()

                        onAccepted: {
                            console.log("Updating wallpaper directory to \"" + this.text + "\"")
                            wallpaperDirSettingFileHandler.setText(this.text)
                        }

                        background: Rectangle {
                            anchors.fill: parent
                            color: Theme.background
                            radius: 10
                            border.color: Theme.primary
                            border.width: 1
                        }
                    }
                }

                // --- WALLPAPER TRANSITION EFFECT SETTING ---
                ColumnLayout {
                    Layout.fillWidth: true
                    Label {
                        id: transitionEffectInputLabel
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        text: "Efecto de transición"
                        Accessible.name: text
                        Accessible.role: Accessible.StaticText
                    }

                    DotfilesComboBox {
                        id: transitionEffectComboBox
                        model: root.transitionEffects
                        currentIndex: root.transitionEffects.indexOf(root.transitionEffect)
                        Layout.fillWidth: true
                        onActivated: {
                            const selectedEffect = root.transitionEffects[index];
                            console.log("Updating wallpaper transition effect to \"" + selectedEffect + "\"")
                            transitionEffectSettingFileHandler.setText(selectedEffect)
                        }
                    }
                }

                // --- OUTPUT SETTINGS ---
                RowLayout {
                    ColumnLayout {
                        Label {
                            id: outputSettingsLabel
                            color: Theme.primary
                            font.family: Theme.fontFamily

                            text: "Monitor de salida"

                            Accessible.name: text
                            Accessible.role: Accessible.StaticText
                        }

                        DotfilesComboBox {
                            id: outputMonitorSelector
                            model: monitorModel
                            textRole: "name"
                            Layout.fillWidth: true

                            property var monitorModel: {
                                let list = [{"name": "All", "isSingleOutput": false}]
                                for (let i = 0; i < Hyprland.monitors.values.length; i++) {
                                    list.push({"name": Hyprland.monitors.values[i].name, "isSingleOutput": true})
                                }
                                return list
                            }

                            Accessible.name: wallpaperDirInputLabel.text
                            Accessible.description: qsTr("Selecciona qué salida cambiar (o cambia todas las salidas)")
                            Accessible.role: Accessible.ComboBox

                        }
                    }

                    ColumnLayout {
                        Label {
                            id: wallpaperPositioningLabel
                            color: Theme.primary
                            font.family: Theme.fontFamily

                            text: "Posición del fondo"

                            Accessible.name: text
                            Accessible.role: Accessible.StaticText
                        }

                        DotfilesComboBox {
                            id: wallpaperPositioningSelector
                            model: [
                                "center",
                                "top-left", "top", "top-right",
                                "left", "right",
                                "bottom-left", "bottom", "bottom-right",
                            ]
                            Layout.fillWidth: true
                            Accessible.name: wallpaperPositioningLabel.text
                            Accessible.description: qsTr("Cómo alinear el fondo al aplicarlo (por defecto, centrado)")
                            Accessible.role: Accessible.ComboBox
                        }
                    }
                }

                DotfilesCheckBox {
                    id: shouldUpdateTheming
                    checked: true
                    text: "Actualizar tema desde el fondo"

                    Accessible.name: text
                    Accessible.description: qsTr("Elegir si actualizar el tema según el nuevo fondo")
                    Accessible.role: Accessible.CheckBox
                }
            }

            Rectangle { 
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.primary
                opacity: 0.3 
            }

            // --- ERROR MSG FOR EMPTY OR INVALID DIRECTORY ---
            Text {
                id: emptyWallpaperDirectoryMsg
                visible: false

                Layout.fillWidth: true
                color: Theme.primary
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter

                text: "No hay imágenes ni vídeos en la carpeta de fondos, "
                    + "o la carpeta no es válida."
            }

            // --- IMAGE GRID ---
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                
                // --- SCROLLING PERFORMANCE FIX ---
                cacheBuffer: 3000
                reuseItems: true 
                
                cellWidth: width / 2
                cellHeight: cellWidth * 0.80

                ScrollBar.vertical: ScrollBar {
                    interactive: true
                }

                model: FolderListModel {
                    id: folderModel
                    folder: root.fileUrl(root.wallpaperFolder)
                    showDirs: false
                    caseSensitive: false
                    
                    sortField: FolderListModel.Name
                    
                    nameFilters: root.nameFiltersFor(searchInput.text.trim())

                    onCountChanged: {
                        emptyWallpaperDirectoryMsg.visible =
                            (count === 0 && status === FolderListModel.Ready)
                        Qt.callLater(root.queueThumbnails)
                    }
                    onStatusChanged: {
                        if (status === FolderListModel.Ready)
                            Qt.callLater(root.queueThumbnails)
                    }
                    Component.onCompleted: {
                        root.thumbnailModel = folderModel
                        root.thumbnailModelReady = true
                        Qt.callLater(root.queueThumbnails)
                    }
                }

                delegate: Item {
                    id: delegateItem

                    width: grid.cellWidth
                    height: grid.cellHeight

                    readonly property bool video: root.isVideoPath(model.filePath)
                    readonly property string thumbnailPath:
                        root.thumbnails[model.filePath] || ""

                    Component.onCompleted: root.enqueueThumbnail(
                        model.filePath, model.fileModified, model.fileSize)

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 8 
                        color: Theme.secondary 
                        
                        border.color: mouseArea.containsMouse ? Theme.primary : "transparent"
                        border.width: 2
                        radius: 10
                        clip: true

                        Rectangle {
                            id: contentMask
                            anchors.fill: parent
                            anchors.margins: 2 
                            radius: 8
                            visible: false
                        }

                        Item {
                            anchors.fill: parent
                            anchors.margins: 2
                            
                            layer.enabled: true
                            layer.effect: OpacityMask {
                                maskSource: contentMask
                            }

                            BusyIndicator {
                                anchors.centerIn: parent
                                width: 30
                                height: 30
                                running: delegateItem.video
                                    ? (root.thumbnailRunning
                                        && root.thumbnailTargetPath === model.filePath)
                                    : thumbnail.status === Image.Loading
                                opacity: running ? 0.5 : 0.0
                            }

                            // Imagen original: se muestra directamente, sin
                            // generar ni modificar nada.
                            Image {
                                id: thumbnail 
                                anchors.fill: parent 
                                visible: !delegateItem.video
                                source: delegateItem.video
                                    ? "" : root.fileUrl(model.filePath)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 250
                                sourceSize.height: 250
                                
                                opacity: status === Image.Ready ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { 
                                        duration: 350 
                                        easing.type: Easing.OutCubic 
                                    }
                                }
                                
                                onStatusChanged: {
                                    if (status === Image.Error) {
                                        console.log("Failed to load image at: " + source);
                                    }
                                }
                            }

                            // Miniatura JPEG generada con ffmpeg en la caché.
                            Image {
                                id: videoThumbnail
                                anchors.fill: parent
                                visible: delegateItem.video
                                    && delegateItem.thumbnailPath !== ""
                                source: delegateItem.video
                                    && delegateItem.thumbnailPath !== ""
                                    ? root.fileUrl(delegateItem.thumbnailPath) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 250
                                sourceSize.height: 250
                                opacity: status === Image.Ready ? 1.0 : 0.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 250 }
                                }

                                onStatusChanged: {
                                    if (status === Image.Error)
                                        console.log("No se pudo cargar la miniatura "
                                            + "del vídeo: " + source)
                                }
                            }

                            // Marcador para los vídeos: sin miniatura (o
                            // mientras se genera) se ve un icono de
                            // reproducción en lugar de una celda vacía.
                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                visible: delegateItem.video
                                    && videoThumbnail.status !== Image.Ready

                                Canvas {
                                    id: playGlyph
                                    width: 34
                                    height: 34
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    onVisibleChanged: if (visible) requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.reset()
                                        ctx.fillStyle = Theme.primary
                                        ctx.beginPath()
                                        ctx.moveTo(10, 6)
                                        ctx.lineTo(28, 17)
                                        ctx.lineTo(10, 28)
                                        ctx.closePath()
                                        ctx.fill()
                                    }

                                    Connections {
                                        target: Theme
                                        function onPrimaryChanged() {
                                            playGlyph.requestPaint()
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.thumbnailRunning
                                        && root.thumbnailTargetPath === model.filePath
                                        ? "Generando vista previa…"
                                        : "Vista previa no disponible"
                                    color: Theme.primary
                                    opacity: 0.75
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                }
                            }

                            // Etiqueta de tipo, para distinguir un vistazo de
                            // imagen y de vídeo aunque la miniatura cargue.
                            Rectangle {
                                visible: delegateItem.video
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
                                height: 18
                                width: videoBadge.implicitWidth + 12
                                radius: 9
                                color: "#cc000000"
                                border.width: 1
                                border.color: Theme.primary
                                opacity: 0.9

                                Text {
                                    id: videoBadge
                                    anchors.centerIn: parent
                                    text: "Vídeo"
                                    color: Theme.primary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            // The text label gets beautifully clipped by the rounded mask at the bottom corners too!
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 22
                                color: "#aa000000" 
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: model.fileName
                                    color: "white"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    width: parent.width - 8
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }
                        }

                        MouseArea {
                            id: mouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            
                            onClicked: {
                                if (delegateItem.video)
                                    root.applyVideo(model.filePath)
                                else
                                    root.applyImage(model.filePath)
                            }
                        }
                    }
                }
            }
        }
    }
}
}
