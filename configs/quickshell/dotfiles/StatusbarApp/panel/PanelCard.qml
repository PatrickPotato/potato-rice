import QtQuick
import qs.CustomTheme

// Tarjeta base del panel del reloj. Mantiene el mismo lenguaje visual que el
// resto de la barra (fondo elevado, borde fino y esquinas redondeadas) y puede
// comportarse como un bloque pulsable que lleva a otra sección.
Rectangle {
    id: card

    property bool interactive: false
    property bool hovered: false
    signal clicked()

    radius: 10
    color: Theme.surface_container
    border.width: 1
    border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b,
        card.interactive && card.hovered ? 0.55 : 0.16)

    Behavior on border.color {
        ColorAnimation { duration: 150 }
    }

    MouseArea {
        anchors.fill: parent
        enabled: card.interactive
        hoverEnabled: card.interactive
        cursorShape: card.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onEntered: card.hovered = true
        onExited: card.hovered = false
        onClicked: card.clicked()
    }
}
