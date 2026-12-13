import QtQuick
import qs.CustomTheme

// Calendario de pared minimalista para el botón que abre la vista de calendario.
Canvas {
    id: canvas

    property color color: Theme.primary

    implicitWidth: 18
    implicitHeight: 18

    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()

        var w = canvas.width
        var h = canvas.height
        var left = w * 0.12
        var top = h * 0.20
        var right = w * 0.88
        var bottom = h * 0.88
        var radius = Math.min(w, h) * 0.12

        ctx.strokeStyle = canvas.color
        ctx.fillStyle = canvas.color
        ctx.lineWidth = Math.max(1.4, Math.min(w, h) * 0.08)

        ctx.beginPath()
        ctx.moveTo(left + radius, top)
        ctx.lineTo(right - radius, top)
        ctx.quadraticCurveTo(right, top, right, top + radius)
        ctx.lineTo(right, bottom - radius)
        ctx.quadraticCurveTo(right, bottom, right - radius, bottom)
        ctx.lineTo(left + radius, bottom)
        ctx.quadraticCurveTo(left, bottom, left, bottom - radius)
        ctx.lineTo(left, top + radius)
        ctx.quadraticCurveTo(left, top, left + radius, top)
        ctx.stroke()

        // Cabecera del calendario.
        ctx.beginPath()
        ctx.moveTo(left, h * 0.38)
        ctx.lineTo(right, h * 0.38)
        ctx.stroke()

        // Argollas.
        var hook = Math.max(1.5, w * 0.10)
        ctx.fillRect(w * 0.32 - hook / 2, h * 0.08, hook, h * 0.20)
        ctx.fillRect(w * 0.68 - hook / 2, h * 0.08, hook, h * 0.20)

        // Puntos de días.
        var dot = Math.max(1, w * 0.07)
        for (var row = 0; row < 2; row++) {
            for (var col = 0; col < 3; col++) {
                ctx.beginPath()
                ctx.arc(w * (0.30 + col * 0.20), h * (0.54 + row * 0.16), dot, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }
}
