import QtQuick
import Quickshell.Services.Mpris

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
        ? (root.player.trackTitle || "Sin título") : ""
    readonly property string artist: {
        if (!root.hasPlayer)
            return ""
        if (root.player.trackArtist && root.player.trackArtist.length > 0)
            return root.player.trackArtist
        if (root.player.trackArtists && root.player.trackArtists.length > 0)
            return root.player.trackArtists
        return ""
    }
    readonly property string album: root.hasPlayer
        ? (root.player.trackAlbum || "") : ""
    readonly property string identity: root.hasPlayer
        ? (root.player.identity || "") : ""
    readonly property bool playing: root.hasPlayer && root.player.isPlaying
    readonly property bool canNext: root.hasPlayer && root.player.canGoNext
    readonly property bool canPrevious: root.hasPlayer && root.player.canGoPrevious

    readonly property string artSource: {
        if (!root.hasPlayer)
            return ""
        let url = root.player.trackArtUrl || ""
        if (url === "")
            return ""
        if (url.indexOf("file://") === 0
                || url.indexOf("http://") === 0
                || url.indexOf("https://") === 0
                || url.indexOf("data:") === 0)
            return url
        if (url.charAt(0) === "/")
            return "file://" + url
        return url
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
