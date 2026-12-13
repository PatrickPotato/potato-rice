import QtQuick
import QtTest
import QtMultimedia
import "../../configs/quickshell/dotfiles/WallpaperApp"

// Emula el ciclo de vida de VideoWallpaperWindow: un LazyLoader que se
// destruye al cambiar a una imagen o al detener el vídeo, y que se recrea al
// reproducir otro archivo. Los vídeos los genera tests/test-wallpaper-qml.sh.
TestCase {
    id: test
    name: "WallpaperVideo"
    when: windowShown

    readonly property string videoA:
        Qt.resolvedUrl("../../.tmp/qml-wallpaper-video-a.mp4")
    readonly property string videoB:
        Qt.resolvedUrl("../../.tmp/qml-wallpaper-video-b.mp4")

    property bool wallpaperActive: false
    property string wallpaperSource: ""

    function playVideo(path) {
        wallpaperSource = path
        wallpaperActive = true
    }

    // Equivale a applyImage(): LiveWallpaper.stop() desactiva la superficie.
    function stopVideo() {
        wallpaperActive = false
        wallpaperSource = ""
    }

    Loader {
        id: loader
        active: test.wallpaperActive && test.wallpaperSource !== ""
        sourceComponent: Component {
            WallpaperVideo {
                width: 160
                height: 90
                source: test.wallpaperSource
            }
        }
    }

    readonly property var player: loader.item

    function waitForDuration(min, max) {
        tryVerify(function() {
            return test.player !== null
                && test.player.hasVideo
                && test.player.duration >= min
                && test.player.duration <= max
        }, 10000)
    }

    function waitForPlayback() {
        tryVerify(function() {
            return test.player.playbackState === MediaPlayer.PlayingState
                && test.player.position > 0
        }, 5000)
    }

    function test_source_change_stops_and_plays_new_video() {
        playVideo(videoA)
        waitForDuration(800, 1300)
        waitForPlayback()

        // La misma superficie recibe otro archivo: debe detener el vídeo
        // anterior y reproducir el nuevo, no quedarse en el último fotograma.
        wallpaperSource = videoB
        waitForDuration(1800, 2300)
        waitForPlayback()
    }

    function test_new_video_destroys_previous_surface() {
        playVideo(videoA)
        waitForDuration(800, 1300)
        waitForPlayback()

        // applyVideo() detiene el vídeo actual antes de activar el siguiente.
        stopVideo()
        tryVerify(function() { return test.player === null }, 5000)

        playVideo(videoB)
        waitForDuration(1800, 2300)
        waitForPlayback()
    }

    function test_video_to_image_to_video_restarts() {
        playVideo(videoA)
        waitForDuration(800, 1300)
        waitForPlayback()

        stopVideo()
        tryVerify(function() { return test.player === null }, 5000)

        playVideo(videoB)
        waitForDuration(1800, 2300)
        waitForPlayback()
    }
}
