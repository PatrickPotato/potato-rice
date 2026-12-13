pragma Singleton
import QtQuick

// Estado compartido del live wallpaper de vídeo.
//
// La ventana que pinta el vídeo (WallpaperApp/VideoWallpaperWindow.qml) y el
// selector de fondos (WallpaperApp/WallpaperWindow.qml) viven en ventanas
// distintas, así que el estado se guarda aquí. Es deliberadamente pequeño: la
// ruta del vídeo, si está activo y el último error de reproducción.
QtObject {
    id: root

    property bool active: false
    property string source: ""
    property string fileName: ""
    property string lastError: ""

    function play(path: string): void {
        if (!path || path === "")
            return
        root.source = path
        root.fileName = path.substring(path.lastIndexOf("/") + 1)
        root.lastError = ""
        root.active = true
    }

    function stop(): void {
        root.active = false
        root.source = ""
        root.fileName = ""
        root.lastError = ""
    }

    // La ventana de vídeo llama aquí si QtMultimedia no puede abrir el archivo
    // (códec ausente, archivo borrado, etc.). Se conserva `source` para que el
    // selector pueda mostrar qué vídeo falló.
    function fail(message: string): void {
        root.lastError = message
        root.active = false
    }
}
