import QtQuick
import QtTest
import LwTest 1.0

// Emula el cableado real de VideoWallpaperWindow: un Loader activo solo
// mientras LiveWallpaper tiene un vídeo y que informa de apertura/cierre de la
// superficie. La PanelWindow de Quickshell no se puede instanciar en
// qmltestrunner, pero el flujo de estado sí es el mismo.
TestCase {
    id: test
    name: "VideoTransition"
    when: windowShown

    Loader {
        id: loader
        active: LiveWallpaper.active && LiveWallpaper.source !== ""

        property bool surfaceReportedOpen: false

        onItemChanged: {
            const open = loader.item !== null
            if (open === loader.surfaceReportedOpen)
                return
            loader.surfaceReportedOpen = open
            if (open)
                LiveWallpaper.surfaceOpened()
            else
                LiveWallpaper.surfaceClosed()
        }

        sourceComponent: Component {
            Item {
                property string loadedSource: LiveWallpaper.source
            }
        }
    }

    function init() {
        LiveWallpaper.stop()
        tryVerify(function() { return loader.item === null }, 5000)
        while (LiveWallpaper.openSurfaces > 0)
            LiveWallpaper.surfaceClosed()
    }

    function waitForVideo(path) {
        tryVerify(function() {
            return loader.item !== null
                && loader.item.loadedSource === path
                && LiveWallpaper.active
                && LiveWallpaper.source === path
        }, 3000)
    }

    function test_video_to_video_returns_to_image_then_loads_new() {
        LiveWallpaper.rememberImage("/images/original.jpg")
        LiveWallpaper.play("/videos/a.mp4")
        waitForVideo("/videos/a.mp4")
        const first = loader.item

        LiveWallpaper.play("/videos/b.mp4")

        // Primero se cierra la superficie anterior: queda visible la imagen.
        tryVerify(function() { return loader.item === null }, 2000)
        compare(LiveWallpaper.active, false)

        // Después se crea una superficie nueva con el segundo vídeo.
        waitForVideo("/videos/b.mp4")
        verify(loader.item !== first)
        compare(LiveWallpaper.returnImage, "/images/original.jpg")
    }

    function test_several_video_switches_keep_working() {
        const videos = ["/videos/a.mp4", "/videos/b.mp4", "/videos/c.mp4"]
        let previous = null
        for (const path of videos) {
            LiveWallpaper.play(path)
            waitForVideo(path)
            if (previous !== null)
                verify(loader.item !== previous)
            previous = loader.item
        }
        compare(LiveWallpaper.source, "/videos/c.mp4")
    }

    function test_video_to_image_to_video_recreates_surface() {
        LiveWallpaper.play("/videos/a.mp4")
        waitForVideo("/videos/a.mp4")
        const first = loader.item

        LiveWallpaper.stop()
        tryVerify(function() { return loader.item === null }, 3000)

        LiveWallpaper.play("/videos/b.mp4")
        waitForVideo("/videos/b.mp4")
        verify(loader.item !== first)
    }
}
