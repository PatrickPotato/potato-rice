import QtQuick
import qs.CustomTheme

// Botón pequeño y reutilizable del panel (reintentar, actualizar, detener).
Rectangle {
    id: root

    property string text: ""
    signal clicked()

    implicitWidth: Math.max(78, label.implicitWidth + 24)
    implicitHeight: 30
    radius: 8
    color: mouse.containsMouse ? Theme.primary : "transparent"
    border.width: 1
    border.color: Theme.primary

    Behavior on color {
        ColorAnimation { duration: 150 }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: mouse.containsMouse ? Theme.background : Theme.primary
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.bold: true
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
