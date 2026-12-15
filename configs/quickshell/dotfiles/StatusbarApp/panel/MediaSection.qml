import QtQuick
import QtQuick.Layouts
import qs.CustomTheme
import "MediaMetadata.js" as MediaMetadata

// Medios: reproductor MPRIS actual con controles de transporte. Si no hay
// reproductor, o el reproductor no expone la acción, se desactiva el botón en
// lugar de mostrar un control que no hace nada.
Item {
    id: root

    property var media

    component TransportButton: Item {
        id: button

        property string kind: "play"
        property bool primary: false
        signal activated()

        implicitWidth: 44
        implicitHeight: 44

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: button.primary
                ? Theme.primary
                : (mouse.containsMouse && button.enabled
                    ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12)
                    : "transparent")
            border.width: button.primary ? 0 : 1
            border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.28)
            opacity: button.enabled ? 1 : 0.35

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }

        TransportIcon {
            anchors.centerIn: parent
            width: 18
            height: 18
            kind: button.kind
            color: button.primary ? Theme.background : Theme.primary
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: button.enabled
            hoverEnabled: true
            cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: button.activated()
        }
    }

    // --- SIN REPRODUCTOR ---
    ColumnLayout {
        anchors.fill: parent
        visible: !root.media || !root.media.hasPlayer
        spacing: 10

        Item { Layout.fillHeight: true }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "♪"
            color: Theme.primary
            opacity: 0.55
            font.family: Theme.fontFamily
            font.pixelSize: 64
        }

        Text {
            Layout.fillWidth: true
            text: "No hay reproducción activa"
            color: Theme.on_background
            font.family: Theme.fontFamily
            font.pixelSize: 16
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            text: "Abre un reproductor compatible con MPRIS (Spotify, VLC, mpv, "
                + "Firefox…) para controlarlo desde aquí."
            color: Theme.on_background
            opacity: 0.6
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }

        Item { Layout.fillHeight: true }
    }

    // --- REPRODUCTOR ---
    ColumnLayout {
        anchors.fill: parent
        visible: root.media && root.media.hasPlayer
        spacing: 8

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 186
            Layout.preferredHeight: 186
            radius: 12
            color: Theme.surface_container_high
            clip: true

            Image {
                anchors.fill: parent
                source: root.media ? root.media.artSource : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                text: "♪"
                color: Theme.primary
                opacity: 0.5
                font.family: Theme.fontFamily
                font.pixelSize: 52
                visible: !root.media || root.media.artSource === ""
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: 4
            text: root.mediaTitle()
            color: Theme.on_background
            font.family: MediaMetadata.fontFamilyFor(
                root.mediaTitle(), Theme.fontFamily, Theme.cjkFontFamily)
            font.pixelSize: 17
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            text: root.media && root.media.artist !== ""
                ? root.media.artist : "Artista desconocido"
            color: Theme.on_background
            opacity: 0.7
            font.family: MediaMetadata.fontFamilyFor(
                root.media && root.media.artist !== ""
                    ? root.media.artist : "Artista desconocido",
                Theme.fontFamily, Theme.cjkFontFamily)
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            text: root.media ? root.media.identity : ""
            color: Theme.on_background
            opacity: 0.45
            font.family: MediaMetadata.fontFamilyFor(
                root.media ? root.media.identity : "",
                Theme.fontFamily, Theme.cjkFontFamily)
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 14

            TransportButton {
                kind: "prev"
                enabled: root.media && root.media.canPrevious
                onActivated: if (root.media) root.media.previous()
            }

            TransportButton {
                kind: root.media && root.media.playing ? "pause" : "play"
                primary: true
                onActivated: if (root.media) root.media.toggle()
            }

            TransportButton {
                kind: "next"
                enabled: root.media && root.media.canNext
                onActivated: if (root.media) root.media.next()
            }
        }

        Item { Layout.preferredHeight: 2 }
    }

    function mediaTitle(): string {
        if (!root.media || !root.media.hasPlayer)
            return ""
        return root.media.title || "Sin título"
    }
}
