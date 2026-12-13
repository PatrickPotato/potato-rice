import QtQuick
import qs.CustomTheme

// Barra de progreso compacta para CPU, RAM, disco y batería.
Item {
    id: root

    property real value: 0        // 0..1
    property color accent: Theme.primary

    implicitHeight: 8

    readonly property real clamped: isNaN(root.value)
        ? 0 : Math.max(0, Math.min(1, root.value))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surface_container_highest
    }

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width * root.clamped
        radius: height / 2
        color: root.accent

        Behavior on width {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            ColorAnimation { duration: 200 }
        }
    }
}
