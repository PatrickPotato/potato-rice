pragma Singleton
import QtQuick

// Estado compartido del live wallpaper de vídeo.
//
// La ventana que pinta el vídeo (WallpaperApp/VideoWallpaperWindow.qml) y el
// selector de fondos (WallpaperApp/WallpaperWindow.qml) viven en ventanas
// distintas, así que el estado se guarda aquí.
//
// Cambiar de vídeo no reutiliza la superficie anterior: se detiene el vídeo,
// se espera a que Quickshell cierre la ventana (surfaceClosed) y solo entonces
// se crea la nueva. Durante ese hueco queda visible la imagen estática de
// awww, que es el fondo de retorno guardado en `returnImage`.
QtObject {
    id: root

    property bool active: false
    property string source: ""
    property string fileName: ""
    property string lastError: ""

    // Imagen estática a la que se vuelve mientras se cierra un vídeo. No se
    // modifica al cambiar de vídeo; solo cuando se aplica una imagen real.
    property string returnImage: ""

    // Vídeo solicitado mientras se espera a que se destruya la superficie
    // anterior. Si se pulsa «Detener» o se elige una imagen, se descarta.
    property string pendingSource: ""

    // Número de superficies de vídeo abiertas (una por pantalla). El nuevo
    // vídeo no arranca hasta que todas hayan confirmado su cierre.
    property int openSurfaces: 0

    // Se incrementa con cada reproducción que arranca. Útil para observadores
    // que necesiten distinguir reproducciones sucesivas.
    property int generation: 0

    function rememberImage(path: string): void {
        if (!path || path === "")
            return
        root.returnImage = path
    }

    // Restaura el fondo guardado sin asumir nada por la extensión. El tipo se
    // decide fuera (MIME) y la ruta se conserva tal cual.
    function restore(path: string, isVideo: bool): void {
        if (!path || path === "")
            return

        if (isVideo) {
            if (root.source === path || root.pendingSource === path)
                return
            root.play(path)
            return
        }

        if (root.active || root.source !== "" || root.pendingSource !== "")
            root.stop()
        root.rememberImage(path)
    }

    function play(path: string): void {
        if (!path || path === "")
            return

        // Si hay un vídeo activo o una superficie cerrándose, primero se
        // detiene. Si había una superficie abierta, el nuevo vídeo espera a
        // que Quickshell confirme su cierre; mientras tanto queda visible la
        // imagen estática de retorno.
        if (root.active || root.source !== "" || root.openSurfaces > 0) {
            const hasOpenSurface = root.openSurfaces > 0
            // Guardar el pendiente antes de desactivar: al cerrar, el
            // LazyLoader puede notificar surfaceClosed de forma síncrona.
            root.pendingSource = path
            root.active = false
            root.source = ""
            root.fileName = ""
            root.lastError = ""
            if (hasOpenSurface)
                return
        }

        root.start(path)
    }

    function start(path: string): void {
        if (!path || path === "")
            return
        pendingTimer.stop()
        root.pendingSource = ""
        root.source = path
        root.fileName = path.substring(path.lastIndexOf("/") + 1)
        root.lastError = ""
        root.active = true
        root.generation += 1
    }

    function surfaceOpened(): void {
        root.openSurfaces += 1
    }

    function surfaceClosed(): void {
        if (root.openSurfaces > 0)
            root.openSurfaces -= 1
        if (root.openSurfaces === 0 && root.pendingSource !== "")
            pendingTimer.restart()
    }

    function stop(): void {
        pendingTimer.stop()
        root.pendingSource = ""
        root.active = false
        root.source = ""
        root.fileName = ""
        root.lastError = ""
    }

    // La ventana de vídeo llama aquí si QtMultimedia no puede abrir el archivo
    // (códec ausente, archivo borrado, etc.). Se conserva `source` para que el
    // selector pueda mostrar qué vídeo falló.
    function fail(message: string): void {
        pendingTimer.stop()
        root.pendingSource = ""
        root.lastError = message
        root.active = false
    }

    // Pequeña pausa tras cerrar la superficie para que awww pinte la imagen de
    // retorno antes de crear el vídeo nuevo.
    property Timer pendingTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            if (root.pendingSource !== "" && root.openSurfaces === 0)
                root.start(root.pendingSource)
        }
    }
}
