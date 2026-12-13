import QtQuick
import QtMultimedia

// Reproductor del fondo animado de vídeo.
//
// Se mantiene separado de VideoWallpaperWindow para poder probar la lógica de
// recarga sin crear una superficie layer-shell. La ventana reutiliza una sola
// instancia mientras cambia de un vídeo a otro: QMediaPlayer adopta la nueva
// fuente, pero se queda detenido y no vuelve a arrancar con autoPlay. Por eso
// play() se solicita explícitamente al cambiar de archivo.
Video {
    id: root

    loops: MediaPlayer.Infinite
    muted: true
    autoPlay: true
    fillMode: VideoOutput.PreserveAspectCrop

    onSourceChanged: {
        if (root.source !== "") {
            // Detiene el vídeo actual antes de arrancar el nuevo. Aunque la
            // ventana se recrea al cambiar de fondo, esto también cubre la
            // reutilización de una misma superficie.
            root.stop()
            root.play()
        }
    }
}
