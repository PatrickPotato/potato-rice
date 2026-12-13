import QtQuick
import QtTest
import LwTest 1.0

// Prueba el estado compartido del fondo animado. El módulo LwTest lo genera
// tests/test-wallpaper-qml.sh enlazando el LiveWallpaper.qml real.
TestCase {
    id: test
    name: "LiveWallpaper"

    SignalSpy {
        id: activeSpy
        target: LiveWallpaper
        signalName: "activeChanged"
    }

    SignalSpy {
        id: generationSpy
        target: LiveWallpaper
        signalName: "generationChanged"
    }

    function init() {
        LiveWallpaper.stop()
        while (LiveWallpaper.openSurfaces > 0)
            LiveWallpaper.surfaceClosed()
        activeSpy.clear()
        generationSpy.clear()
    }

    function test_second_video_waits_for_previous_surface_close() {
        LiveWallpaper.rememberImage("/images/original.jpg")
        LiveWallpaper.play("/videos/primero.mp4")
        compare(LiveWallpaper.active, true)
        compare(LiveWallpaper.source, "/videos/primero.mp4")
        const firstGeneration = LiveWallpaper.generation
        LiveWallpaper.surfaceOpened()
        compare(LiveWallpaper.openSurfaces, 1)

        activeSpy.clear()
        generationSpy.clear()

        // Elegir otro vídeo debe detener el actual, pero no arrancar el nuevo
        // hasta que Quickshell confirme que la superficie anterior se cerró.
        LiveWallpaper.play("/videos/segundo.mp4")
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")
        compare(LiveWallpaper.pendingSource, "/videos/segundo.mp4")
        compare(LiveWallpaper.openSurfaces, 1)
        compare(activeSpy.count, 1) // true -> false
        wait(250)
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")

        LiveWallpaper.surfaceClosed()
        tryVerify(function() {
            return LiveWallpaper.active
                && LiveWallpaper.source === "/videos/segundo.mp4"
        }, 2000)
        compare(LiveWallpaper.pendingSource, "")
        compare(LiveWallpaper.generation, firstGeneration + 1)
        compare(generationSpy.count, 1)
        compare(LiveWallpaper.returnImage, "/images/original.jpg")
    }

    function test_multiple_video_switches_close_each_time() {
        LiveWallpaper.play("/videos/a.mp4")
        LiveWallpaper.surfaceOpened()
        for (const next of ["/videos/b.mp4", "/videos/c.mp4", "/videos/d.mp4"]) {
            LiveWallpaper.play(next)
            compare(LiveWallpaper.active, false)
            compare(LiveWallpaper.pendingSource, next)
            LiveWallpaper.surfaceClosed()
            tryVerify(function() {
                return LiveWallpaper.active && LiveWallpaper.source === next
            }, 2000)
            LiveWallpaper.surfaceOpened()
        }
    }

    function test_stop_cancels_pending_video() {
        LiveWallpaper.play("/videos/primero.mp4")
        LiveWallpaper.surfaceOpened()
        LiveWallpaper.play("/videos/segundo.mp4")
        compare(LiveWallpaper.pendingSource, "/videos/segundo.mp4")

        // «Detener» descarta también el vídeo que estaba esperando.
        LiveWallpaper.stop()
        compare(LiveWallpaper.pendingSource, "")
        LiveWallpaper.surfaceClosed()
        wait(250)
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")
    }

    function test_stop_clears_state_but_keeps_return_image() {
        LiveWallpaper.rememberImage("/images/original.jpg")
        LiveWallpaper.play("/videos/primero.mp4")
        LiveWallpaper.stop()

        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")
        compare(LiveWallpaper.fileName, "")
        compare(LiveWallpaper.lastError, "")
        compare(LiveWallpaper.returnImage, "/images/original.jpg")
    }

    function test_video_switches_keep_original_return_image() {
        LiveWallpaper.rememberImage("/images/original.jpg")
        LiveWallpaper.play("/videos/a.mp4")
        LiveWallpaper.surfaceOpened()

        for (const next of ["/videos/b.mp4", "/videos/c.mp4"]) {
            LiveWallpaper.play(next)
            compare(LiveWallpaper.returnImage, "/images/original.jpg")
            LiveWallpaper.surfaceClosed()
            tryVerify(function() {
                return LiveWallpaper.active && LiveWallpaper.source === next
            }, 2000)
            LiveWallpaper.surfaceOpened()
        }

        // Cambiar de vídeo nunca sustituye la imagen de retorno.
        compare(LiveWallpaper.returnImage, "/images/original.jpg")
    }

    function test_restore_video_preserves_original_path_and_extension() {
        // Aunque la extensión no sea de vídeo, el tipo detectado manda: la
        // ruta debe conservarse exactamente como está guardada.
        LiveWallpaper.restore("/videos/fondo-animado.mp3", true)
        compare(LiveWallpaper.active, true)
        compare(LiveWallpaper.source, "/videos/fondo-animado.mp3")
        compare(LiveWallpaper.fileName, "fondo-animado.mp3")
    }

    function test_restore_same_video_does_not_restart_it() {
        LiveWallpaper.restore("/videos/fondo.mp4", true)
        const generation = LiveWallpaper.generation
        LiveWallpaper.restore("/videos/fondo.mp4", true)
        compare(LiveWallpaper.generation, generation)
        compare(LiveWallpaper.source, "/videos/fondo.mp4")
    }

    function test_restore_image_stops_video_and_sets_return_image() {
        LiveWallpaper.restore("/videos/fondo.mp4", true)
        LiveWallpaper.restore("/imagenes/fondo.png", false)
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")
        compare(LiveWallpaper.returnImage, "/imagenes/fondo.png")
    }

    function test_waits_for_all_screens_before_starting_next_video() {
        LiveWallpaper.play("/videos/a.mp4")
        LiveWallpaper.surfaceOpened()
        LiveWallpaper.surfaceOpened()
        compare(LiveWallpaper.openSurfaces, 2)

        LiveWallpaper.play("/videos/b.mp4")
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.pendingSource, "/videos/b.mp4")

        // Con una pantalla aún abierta no debe arrancar el siguiente vídeo.
        LiveWallpaper.surfaceClosed()
        wait(250)
        compare(LiveWallpaper.active, false)
        compare(LiveWallpaper.source, "")

        LiveWallpaper.surfaceClosed()
        tryVerify(function() {
            return LiveWallpaper.active
                && LiveWallpaper.source === "/videos/b.mp4"
        }, 2000)
    }
}
