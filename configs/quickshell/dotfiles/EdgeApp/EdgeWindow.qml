import Quickshell
import Quickshell.Wayland
import QtQuick

// Superficie transparente de pocos píxeles en un borde de la pantalla.
// Solo observa el puntero: no acepta clics ni roba el foco del teclado, así que
// el resto de la interfaz sigue funcionando igual. La usa EdgeActivation.
PanelWindow {
    id: root

    required property var targetScreen
    property string edge: "top"
    property int thickness: 3
    property bool active: true

    signal edgeEntered()
    signal edgeExited()

    screen: root.targetScreen
    visible: root.active && root.targetScreen !== null

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-edge-" + root.edge
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"

    // El borde superior ocupa todo el ancho; los laterales, toda la altura.
    anchors {
        top: root.edge === "top" || root.edge === "left"
            || root.edge === "right"
        bottom: root.edge === "left" || root.edge === "right"
        left: root.edge === "top" || root.edge === "left"
        right: root.edge === "top" || root.edge === "right"
    }

    implicitWidth: root.edge === "top" ? 0 : root.thickness
    implicitHeight: root.edge === "top" ? root.thickness : 0

    // Si la pantalla o el borde se desactivan mientras el puntero está encima,
    // se avisa igualmente para que EdgeActivation cancele la demora y el latch.
    onActiveChanged: {
        if (!active)
            root.edgeExited()
    }
    onVisibleChanged: {
        if (!visible)
            root.edgeExited()
    }
    onTargetScreenChanged: root.edgeExited()

    Item {
        anchors.fill: parent

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hover.hovered)
                    root.edgeEntered()
                else
                    root.edgeExited()
            }
        }
    }
}
