import QtQuick
import qs.CustomTheme

// Iconos de transporte dibujados a mano: no dependen de una fuente de iconos
// concreta ni de glifos que puedan faltar en el sistema.
Canvas {
    id: canvas

    property string kind: "play"   // play | pause | prev | next
    property color color: Theme.primary

    implicitWidth: 18
    implicitHeight: 18

    onKindChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = canvas.color

        var w = canvas.width
        var h = canvas.height

        function triangle(x1, y1, x2, y2, x3, y3) {
            ctx.beginPath()
            ctx.moveTo(x1, y1)
            ctx.lineTo(x2, y2)
            ctx.lineTo(x3, y3)
            ctx.closePath()
            ctx.fill()
        }

        if (canvas.kind === "pause") {
            ctx.fillRect(w * 0.28, h * 0.22, w * 0.14, h * 0.56)
            ctx.fillRect(w * 0.58, h * 0.22, w * 0.14, h * 0.56)
        } else if (canvas.kind === "prev") {
            ctx.fillRect(w * 0.22, h * 0.22, w * 0.10, h * 0.56)
            triangle(w * 0.80, h * 0.20, w * 0.80, h * 0.80, w * 0.36, h * 0.50)
        } else if (canvas.kind === "next") {
            ctx.fillRect(w * 0.68, h * 0.22, w * 0.10, h * 0.56)
            triangle(w * 0.20, h * 0.20, w * 0.20, h * 0.80, w * 0.64, h * 0.50)
        } else {
            triangle(w * 0.30, h * 0.20, w * 0.30, h * 0.80, w * 0.80, h * 0.50)
        }
    }
}
