import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "MediaMetadata.js" as MediaMetadata

// Adaptador de solo lectura sobre MPRIS. Elige el reproductor que esté sonando
// y, si ninguno lo está, el primero que exista. Todas las propiedades se
// actualizan solas porque MprisPlayer notifica sus cambios.
QtObject {
    id: root

    readonly property var players: Mpris.players ? Mpris.players.values : []

    readonly property var player: {
        let list = root.players
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying)
                return list[i]
        }
        return list.length > 0 ? list[0] : null
    }

    readonly property bool hasPlayer: root.player !== null
    readonly property bool hasTrack: root.hasPlayer
        && (root.player.trackTitle || "").length > 0

    readonly property string title: root.hasPlayer
        ? MediaMetadata.displayText(root.player.trackTitle, "Sin título") : ""
    readonly property string artist: {
        if (!root.hasPlayer)
            return ""
        let artist = MediaMetadata.cleanText(root.player.trackArtist)
        if (artist !== "")
            return artist
        return MediaMetadata.cleanText(root.player.trackArtists)
    }
    readonly property string album: root.hasPlayer
        ? MediaMetadata.cleanText(root.player.trackAlbum) : ""
    readonly property string identity: root.hasPlayer
        ? MediaMetadata.cleanText(root.player.identity) : ""
    readonly property bool playing: root.hasPlayer && root.player.isPlaying
    readonly property bool canNext: root.hasPlayer && root.player.canGoNext
    readonly property bool canPrevious: root.hasPlayer && root.player.canGoPrevious

    // Flow publica en MPRIS la miniatura del vídeo de YouTube. Para ese
    // reproductor se intenta resolver una portada de álbum cuadrada a partir de
    // los metadatos; los demás reproductores conservan exactamente su artwork.
    readonly property bool isFlow: root.hasPlayer
        && MediaMetadata.isFlow(root.identity)
    readonly property string fallbackArtSource: root.hasPlayer
        ? MediaMetadata.artworkUrl(root.player.trackArtUrl) : ""

    readonly property string trackKey: root.hasTrack
        ? [root.identity, root.title, root.artist, root.album].join("\u001f") : ""

    // Clave de la pista cuyo resultado (positivo o negativo) ya se conoce.
    property string currentLookupKey: ""
    property string runningLookupKey: ""
    property string lastArtworkOutput: ""
    property string albumArtUrl: ""

    // Mientras se busca, o si no hay resultado, sigue visible la miniatura.
    readonly property string artSource: {
        if (root.currentLookupKey === root.trackKey
                && root.albumArtUrl !== "")
            return root.albumArtUrl
        return root.fallbackArtSource
    }

    onTrackKeyChanged: root.refreshAlbumArt()
    Component.onCompleted: root.refreshAlbumArt()

    function isFlowTrack(): bool {
        return root.hasPlayer && MediaMetadata.isFlow(root.identity)
    }

    function refreshAlbumArt(): void {
        if (!root.isFlowTrack() || root.trackKey === "") {
            root.currentLookupKey = ""
            root.runningLookupKey = ""
            root.albumArtUrl = ""
            if (artworkProcess.running)
                artworkProcess.running = false
            return
        }

        if (root.currentLookupKey === root.trackKey)
            return

        // La pista cambió: la portada anterior ya no corresponde. La búsqueda
        // en curso puede terminar, pero su resultado solo se aplicará si sigue
        // siendo la pista actual.
        root.albumArtUrl = ""
        root.currentLookupKey = ""
        if (!artworkProcess.running)
            root.startArtworkLookup()
    }

    function startArtworkLookup(): void {
        if (!root.isFlowTrack() || root.trackKey === ""
                || root.currentLookupKey === root.trackKey
                || artworkProcess.running)
            return

        root.runningLookupKey = root.trackKey
        root.lastArtworkOutput = ""
        artworkProcess.command = [
            Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-flow-artwork",
            "--title", root.title,
            "--artist", root.artist,
            "--album", root.album
        ]
        artworkProcess.running = true
    }

    function completeArtworkLookup(): void {
        const key = root.runningLookupKey
        root.runningLookupKey = ""

        if (key !== "" && key === root.trackKey) {
            root.currentLookupKey = key
            root.albumArtUrl = root.lastArtworkOutput
        }

        // Si la pista volvió a cambiar mientras se consultaba, empieza la
        // búsqueda de la pista actual sin bloquear la interfaz.
        Qt.callLater(root.refreshAlbumArt)
    }

    // Proceso asíncrono: la UI nunca espera a la red. El script usa caché y
    // devuelve una cadena vacía cuando no encuentra una portada fiable.
    property var artworkLookup: Process {
        id: artworkProcess

        stdout: StdioCollector {
            onStreamFinished: root.lastArtworkOutput = this.text.trim()
        }

        onExited: root.completeArtworkLookup()
    }

    function toggle(): void {
        if (root.hasPlayer)
            root.player.togglePlaying()
    }

    function next(): void {
        if (root.canNext)
            root.player.next()
    }

    function previous(): void {
        if (root.canPrevious)
            root.player.previous()
    }
}
