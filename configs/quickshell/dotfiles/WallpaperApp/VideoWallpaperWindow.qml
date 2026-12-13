import Quickshell
import Quickshell.Wayland
import QtQuick
import QtMultimedia
import qs.CustomTheme

// Pinta un vídeo como fondo de escritorio usando una superficie layer-shell en
// la capa Background. No depende de mpvpaper/swww: Quickshell ya crea la
// superficie y QtMultimedia (con el backend FFmpeg instalado) decodifica el
// vídeo. Se crea una instancia por pantalla.
Variants {
    id: root

    model: Quickshell.screens

    // encodeURIComponent por segmento: espacios, #, ? y % llegan al archivo
    // correcto en lugar de interpretarse como partes de la URL.
    function fileUrl(path): string {
        if (!path || path === "")
            return ""
        if (path.indexOf("file://") === 0)
            return path
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    LazyLoader {
        id: loader

        required property var modelData

        // La ventana se destruye al detener el vídeo y se vuelve a crear al
        // activarlo. Reutilizar la misma superficie dejaba el fondo en negro
        // tras alternar vídeo -> imagen -> vídeo: una instancia nueva arranca
        // con el decodificador y la superficie limpios.
        active: LiveWallpaper.active && LiveWallpaper.source !== ""

        PanelWindow {
            id: wallpaperWindow

            screen: loader.modelData

            // Transparente, no negro: si el vídeo tarda en pintar o falla, se
            // sigue viendo el fondo estático de awww en lugar de un hueco negro.
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "quickshell-live-wallpaper"
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }

            Video {
                id: video
                anchors.fill: parent

                source: LiveWallpaper.source !== ""
                    ? root.fileUrl(LiveWallpaper.source) : ""
                loops: MediaPlayer.Infinite
                muted: true
                autoPlay: true
                fillMode: VideoOutput.PreserveAspectCrop

                // En algunos backends autoPlay no basta cuando la fuente llega
                // después de crear la superficie; al detectarse el flujo de
                // vídeo se pide reproducir explícitamente.
                onHasVideoChanged: {
                    if (hasVideo && wallpaperWindow.visible)
                        video.play()
                }

                onErrorOccurred: function(error, errorString) {
                    if (errorString && errorString.length > 0)
                        LiveWallpaper.fail("No se pudo reproducir el vídeo: " + errorString)
                    else
                        LiveWallpaper.fail("No se pudo reproducir el vídeo. Revisa el códec o el archivo.")
                }
            }

            Component.onCompleted: {
                if (video.source !== "")
                    video.play()
            }

            onVisibleChanged: {
                if (visible)
                    video.play()
                else
                    video.stop()
            }
        }
    }
}
