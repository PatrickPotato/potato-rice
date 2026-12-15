import Quickshell
import Quickshell.Io
import QtQuick

// Activación de las interfaces al acercar el puntero a los bordes exteriores
// de cada pantalla:
//
//   superior -> Status Bar
//   derecho  -> sidebar
//   izquierdo-> selector de fondos
//
// Es una alternativa a los clic y atajos existentes: no los sustituye. Cada
// borde se implementa con una superficie layer-shell de 3 px que solo observa
// el puntero (HoverHandler), sin polling y sin robar el teclado.
//
// Prioridad en las esquinas: superior > derecho > izquierdo. Así el borde
// superior gana en las dos esquinas de arriba; unos píxeles más abajo, al
// abandonar la franja superior, se activa el lateral correspondiente.
//
// Configuración (se recarga al guardar):
//   ~/.config/dotfiles/settings/edge-activation.json
//
//   {
//       "enabled": true,
//       "delayMs": 260,
//       "top": true,
//       "right": true,
//       "left": true
//   }
//
// Los bordes interiores entre monitores se detectan por geometría y no se
// activan: solo cuentan los bordes realmente exteriores.
Item {
    id: root

    width: 0
    height: 0

    signal topTriggered()
    signal rightTriggered()
    signal leftTriggered()
    // El puntero abandonó la franja superior. La Status Bar lo usa para
    // reanudar su ocultación si no ha entrado en la propia barra.
    signal topExited()

    property bool enabled: true
    property int delayMs: 260
    property bool topEnabled: true
    property bool rightEnabled: true
    property bool leftEnabled: true

    // Prioridad de las esquinas. El orden importa.
    readonly property var priority: ["top", "right", "left"]

    // Claves "borde|pantalla". Así dos monitores pueden compartir el mismo
    // borde sin que salir de uno cancele el estado del otro.
    property var hovered: ({})
    property var latched: ({})
    property string activeEdge: ""

    // Estado de puntero por borde. Los paneles lo leen para no cerrarse
    // mientras el cursor todavía está en su zona de activación.
    readonly property bool topHovered: root.edgeHovered("top")
    readonly property bool rightHovered: root.edgeHovered("right")
    readonly property bool leftHovered: root.edgeHovered("left")

    FileView {
        id: configFile
        path: Qt.url(Quickshell.env("HOME")
            + "/.config/dotfiles/settings/edge-activation.json")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onLoaded: root.applyConfig(this.text())
        onFileChanged: this.reload()
        onLoadFailed: root.applyConfig("")
    }

    Timer {
        id: edgeTimer
        interval: root.delayMs
        repeat: false
        onTriggered: root.fire()
    }

    // Evita reabrir en bucle si un panel aparece justo debajo del puntero y
    // vuelve a cerrarse sin que el cursor se mueva.
    Timer {
        id: cooldown
        interval: 600
        repeat: false
    }

    function parseConfig(src): var {
        let raw = String(src || "")
        raw = raw.replace(/\/\*[\s\S]*?\*\//g, "")
        raw = raw.replace(/^\s*\/\/.*$/gm, "")
        if (raw.trim() === "")
            return {}
        try {
            return JSON.parse(raw)
        } catch (e) {
            try {
                return JSON.parse(raw.replace(/,(\s*[}\]])/g, "$1"))
            } catch (e2) {
                console.warn("edge-activation: no se pudo leer la"
                    + " configuración; se usan los valores por defecto")
                return {}
            }
        }
    }

    function applyConfig(src): void {
        let cfg = parseConfig(src)
        root.enabled = cfg.enabled !== false
        let delay = Number(cfg.delayMs)
        root.delayMs = isFinite(delay)
            ? Math.max(0, Math.min(5000, Math.round(delay))) : 260
        root.topEnabled = cfg.top !== false
        root.rightEnabled = cfg.right !== false
        root.leftEnabled = cfg.left !== false
        root.resetState()
    }

    function resetState(): void {
        let hadTop = root.edgeHovered("top")
        edgeTimer.stop()
        root.hovered = ({})
        root.latched = ({})
        root.activeEdge = ""
        if (hadTop)
            root.topExited()
    }

    function edgeHovered(edge): bool {
        let prefix = edge + "|"
        for (let key in root.hovered) {
            if (root.hovered[key] && key.indexOf(prefix) === 0)
                return true
        }
        return false
    }

    function edgeEnabled(edge): bool {
        if (edge === "top")
            return root.topEnabled
        if (edge === "right")
            return root.rightEnabled
        if (edge === "left")
            return root.leftEnabled
        return false
    }

    // Solapamiento real entre dos intervalos; tocarse en una esquina no cuenta.
    function rangesOverlap(aStart, aEnd, bStart, bEnd): bool {
        return Math.min(aEnd, bEnd) - Math.max(aStart, bStart) > 1
    }

    // Un borde es exterior si ninguna otra pantalla lo toca por fuera. Por
    // ejemplo, dos monitores uno al lado del otro comparten un borde interior
    // que no debe activar nada.
    function isOuterEdge(screen, edge): bool {
        if (!screen)
            return false
        let list = Quickshell.screens
        if (!list)
            return false

        for (let i = 0; i < list.length; i++) {
            let other = list[i]
            if (!other || other.name === screen.name)
                continue

            if (edge === "top"
                    && Math.abs((other.y + other.height) - screen.y) <= 1
                    && rangesOverlap(other.x, other.x + other.width,
                        screen.x, screen.x + screen.width))
                return false

            if (edge === "left"
                    && Math.abs((other.x + other.width) - screen.x) <= 1
                    && rangesOverlap(other.y, other.y + other.height,
                        screen.y, screen.y + screen.height))
                return false

            if (edge === "right"
                    && Math.abs(other.x - (screen.x + screen.width)) <= 1
                    && rangesOverlap(other.y, other.y + other.height,
                        screen.y, screen.y + screen.height))
                return false
        }
        return true
    }

    function edgeActive(screen, edge): bool {
        return root.enabled && root.edgeEnabled(edge)
            && root.isOuterEdge(screen, edge)
    }

    function edgeEntered(edge, screenName): void {
        if (!root.enabled || !root.edgeEnabled(edge))
            return
        let map = Object.assign({}, root.hovered)
        map[edge + "|" + screenName] = true
        root.hovered = map
        root.recompute()
    }

    function edgeExited(edge, screenName): void {
        let map = Object.assign({}, root.hovered)
        map[edge + "|" + screenName] = false
        root.hovered = map

        // El latch es por borde, no por pantalla: si el puntero sigue en el
        // mismo borde de otro monitor no debe volver a abrirse el panel.
        if (!root.edgeHovered(edge)) {
            let latch = Object.assign({}, root.latched)
            latch[edge] = false
            root.latched = latch
            if (edge === "top")
                root.topExited()
        }
        root.recompute()
    }

    function recompute(): void {
        let next = ""
        for (let i = 0; i < root.priority.length; i++) {
            let edge = root.priority[i]
            if (root.edgeHovered(edge) && root.edgeEnabled(edge)) {
                next = edge
                break
            }
        }

        if (next === root.activeEdge) {
            if (next === "")
                edgeTimer.stop()
            return
        }

        root.activeEdge = next
        edgeTimer.stop()
        if (next === "" || root.latched[next])
            return
        edgeTimer.restart()
    }

    function fire(): void {
        let edge = root.activeEdge
        if (edge === "" || !root.enabled || !root.edgeEnabled(edge)
                || root.latched[edge] || cooldown.running)
            return

        let latch = Object.assign({}, root.latched)
        latch[edge] = true
        root.latched = latch
        cooldown.restart()

        if (edge === "top")
            root.topTriggered()
        else if (edge === "right")
            root.rightTriggered()
        else
            root.leftTriggered()
    }

    onEnabledChanged: {
        if (!enabled)
            root.resetState()
    }
    onTopEnabledChanged: root.resetState()
    onRightEnabledChanged: root.resetState()
    onLeftEnabledChanged: root.resetState()
    onDelayMsChanged: {
        if (edgeTimer.running)
            edgeTimer.restart()
    }

    Variants {
        model: Quickshell.screens

        delegate: EdgeWindow {
            required property var modelData

            targetScreen: modelData
            edge: "top"
            active: root.edgeActive(modelData, "top")
            onEdgeEntered: root.edgeEntered("top", modelData.name)
            onEdgeExited: root.edgeExited("top", modelData.name)
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: EdgeWindow {
            required property var modelData

            targetScreen: modelData
            edge: "right"
            active: root.edgeActive(modelData, "right")
            onEdgeEntered: root.edgeEntered("right", modelData.name)
            onEdgeExited: root.edgeExited("right", modelData.name)
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: EdgeWindow {
            required property var modelData

            targetScreen: modelData
            edge: "left"
            active: root.edgeActive(modelData, "left")
            onEdgeEntered: root.edgeEntered("left", modelData.name)
            onEdgeExited: root.edgeExited("left", modelData.name)
        }
    }
}
