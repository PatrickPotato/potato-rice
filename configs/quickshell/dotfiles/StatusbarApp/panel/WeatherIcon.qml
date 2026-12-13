import QtQuick
import qs.CustomTheme

// Icono de clima dibujado con Canvas. Las categorías son las que produce
// WeatherService a partir de los códigos de Open-Meteo, así que el icono nunca
// depende de una fuente de emojis instalada.
Canvas {
    id: canvas

    // clear | partly | cloud | rain | storm | snow | fog
    property string category: "cloud"
    property bool night: false

    property color sunColor: Theme.primary
    property color cloudColor: Theme.on_surface_variant
    property color rainColor: Theme.tertiary

    implicitWidth: 40
    implicitHeight: 40

    onCategoryChanged: requestPaint()
    onNightChanged: requestPaint()
    onSunColorChanged: requestPaint()
    onCloudColorChanged: requestPaint()
    onRainColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()

        var w = canvas.width
        var h = canvas.height
        var s = Math.min(w, h)
        var cx = w / 2
        var cy = h / 2

        function ray(x, y, r, angle) {
            var inner = r * 1.35
            var outer = r * 1.75
            ctx.beginPath()
            ctx.moveTo(x + Math.cos(angle) * inner, y + Math.sin(angle) * inner)
            ctx.lineTo(x + Math.cos(angle) * outer, y + Math.sin(angle) * outer)
            ctx.stroke()
        }

        function sun(x, y, r) {
            ctx.fillStyle = canvas.sunColor
            ctx.beginPath()
            ctx.arc(x, y, r, 0, Math.PI * 2)
            ctx.fill()

            ctx.strokeStyle = canvas.sunColor
            ctx.lineWidth = Math.max(1.5, s * 0.045)
            ctx.lineCap = "round"
            for (var i = 0; i < 8; i++)
                ray(x, y, r, (Math.PI / 4) * i)
        }

        function moon(x, y, r) {
            ctx.fillStyle = canvas.sunColor
            ctx.beginPath()
            ctx.arc(x, y, r, 0, Math.PI * 2)
            ctx.fill()

            // Recorte de la sombra para formar el cuarto creciente.
            ctx.globalCompositeOperation = "destination-out"
            ctx.beginPath()
            ctx.arc(x + r * 0.55, y - r * 0.35, r * 0.92, 0, Math.PI * 2)
            ctx.fill()
            ctx.globalCompositeOperation = "source-over"
        }

        function cloud(x, y, scale) {
            ctx.fillStyle = canvas.cloudColor
            ctx.beginPath()
            ctx.arc(x - scale * 0.22, y + scale * 0.02, scale * 0.18, 0, Math.PI * 2)
            ctx.arc(x, y - scale * 0.08, scale * 0.24, 0, Math.PI * 2)
            ctx.arc(x + scale * 0.24, y + scale * 0.03, scale * 0.17, 0, Math.PI * 2)
            ctx.rect(x - scale * 0.40, y + scale * 0.03, scale * 0.80, scale * 0.16)
            ctx.fill()
        }

        function drops(count) {
            ctx.fillStyle = canvas.rainColor
            for (var i = 0; i < count; i++) {
                var dx = cx + (i - (count - 1) / 2) * s * 0.16
                ctx.beginPath()
                ctx.arc(dx, cy + s * 0.36, s * 0.035, 0, Math.PI * 2)
                ctx.fill()
            }
        }

        if (canvas.category === "clear") {
            if (canvas.night)
                moon(cx, cy, s * 0.26)
            else
                sun(cx, cy, s * 0.22)
        } else if (canvas.category === "partly") {
            if (canvas.night)
                moon(cx - s * 0.16, cy - s * 0.10, s * 0.17)
            else
                sun(cx - s * 0.16, cy - s * 0.10, s * 0.14)
            cloud(cx + s * 0.08, cy + s * 0.12, s * 0.62)
        } else if (canvas.category === "rain") {
            cloud(cx, cy - s * 0.08, s * 0.78)
            drops(3)
        } else if (canvas.category === "storm") {
            cloud(cx, cy - s * 0.10, s * 0.80)
            ctx.fillStyle = canvas.sunColor
            ctx.beginPath()
            ctx.moveTo(cx + s * 0.05, cy + s * 0.14)
            ctx.lineTo(cx - s * 0.10, cy + s * 0.38)
            ctx.lineTo(cx + s * 0.02, cy + s * 0.38)
            ctx.lineTo(cx - s * 0.04, cy + s * 0.56)
            ctx.lineTo(cx + s * 0.18, cy + s * 0.28)
            ctx.lineTo(cx + s * 0.05, cy + s * 0.28)
            ctx.closePath()
            ctx.fill()
        } else if (canvas.category === "snow") {
            cloud(cx, cy - s * 0.10, s * 0.78)
            ctx.fillStyle = canvas.rainColor
            for (var i = 0; i < 3; i++) {
                var dx = cx + (i - 1) * s * 0.17
                ctx.beginPath()
                ctx.arc(dx, cy + s * 0.34, s * 0.035, 0, Math.PI * 2)
                ctx.fill()
            }
        } else if (canvas.category === "fog") {
            ctx.strokeStyle = canvas.cloudColor
            ctx.lineWidth = Math.max(2, s * 0.07)
            ctx.lineCap = "round"
            for (var j = 0; j < 3; j++) {
                var y = cy + (j - 1) * s * 0.20
                ctx.beginPath()
                ctx.moveTo(cx - s * 0.30, y)
                ctx.lineTo(cx + s * 0.30, y)
                ctx.stroke()
            }
        } else {
            cloud(cx, cy, s * 0.82)
        }
    }
}
