import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import qs.CustomTheme

PanelWindow {
    id: root

    // --- apariencia ---
    property int iconSize: 40
    property int itemSize: Math.round(iconSize * 1.5)
    property int pillHeight: Math.round(iconSize * 1.8)

    // --- config ---
    property string configPath: Quickshell.env("HOME") + "/.config/dotfiles-dock/config.json"
    property bool dockEnabled: true
    property bool autohide: false
    property var pinnedApps: [] // list of desktop/app ids

    // --- visibility / autohide ---
    readonly property bool revealed: !autohide || hoverArea.containsMouse || hotHover.hovered || contextMenu.visible || dragState.active
    property int hideDelayMs: 350

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "dotfiles-dock"
    exclusionMode: (dockEnabled && !autohide) ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (dockEnabled && !autohide) ? (pill.height + 10) : 0

    screen: {
        const screens = Quickshell.screens
        if (!screens || screens.length === 0) return null
        const monitors = Hyprland.monitors.values
        for (let i = 0; i < monitors.length; i++) {
            if (monitors[i].id !== 0) continue
            for (let s = 0; s < screens.length; s++)
                if (screens[s].name === monitors[i].name) return screens[s]
        }
        return screens[0]
    }

    anchors { bottom: true; left: true; right: true }
    implicitHeight: dockEnabled ? (pill.height + 28) : 1
    color: "transparent"
    visible: dockEnabled

    mask: Region { item: revealed ? pill : hotZone }

    Item {
        id: hotZone
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(260, pill.width + 120)
        height: 8
        HoverHandler { id: hotHover }
    }

    QtObject {
        id: dragState
        property bool active: false
        property string key: ""
        property int sourceIndex: -1
    }

    // --- config load/save ---
    function loadConfig() { loadProc.running = true }
    function saveConfig() {
        const obj = { pinned: root.pinnedApps, enabled: root.dockEnabled, autohide: root.autohide }
        saveProc.command = ["bash", "-c", "mkdir -p \"$HOME/.config/dotfiles-dock\" && cat > \"$HOME/.config/dotfiles-dock/config.json\" <<'JSON'\n" + JSON.stringify(obj, null, 2) + "\nJSON\n"]
        saveProc.running = true
    }

    Process {
        id: loadProc
        command: ["bash", "-c", "cat \"$HOME/.config/dotfiles-dock/config.json\" 2>/dev/null || echo '{}' "]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(this.text.trim() || "{}")
                    if (Array.isArray(obj.pinned)) root.pinnedApps = obj.pinned
                    if (typeof obj.enabled === "boolean") root.dockEnabled = obj.enabled
                    if (typeof obj.autohide === "boolean") root.autohide = obj.autohide
                } catch(e) { console.log("dock config parse error", e) }
            }
        }
    }
    Process { id: saveProc }
    Component.onCompleted: loadConfig()

    // --- desktop entry helpers ---
    function lookupEntry(appId) {
        if (!appId) return null
        const direct = DesktopEntries.heuristicLookup(appId)
        if (direct) return direct
        const wanted = (""+appId).toLowerCase()
        const apps = DesktopEntries.applications.values
        for (let i = 0; i < apps.length; i++) {
            const cmd = apps[i].command
            if (!cmd || cmd.length === 0) continue
            const exe = (""+cmd[0]).split("/").pop().toLowerCase()
            if (exe === wanted) return apps[i]
        }
        return null
    }
    function entryKey(appId) {
        if (!appId) return ""
        const e = lookupEntry(appId)
        return e ? e.id : (""+appId).toLowerCase()
    }
    function iconFor(entry, appId) {
        const raw = ("" + (entry && entry.icon ? entry.icon : "")).trim().replace(/^image:\/\/icon\//, "").split("?")[0].trim()
        const name = raw.length > 0 ? raw : (appId ? (""+appId) : "application-x-executable")
        return Quickshell.iconPath(name, "application-x-executable")
    }
    function isPinned(key) {
        for (let i = 0; i < pinnedApps.length; i++) if (entryKey(pinnedApps[i]) === key) return true
        return false
    }
    function pinApp(key) { if (!key || isPinned(key)) return; pinnedApps = pinnedApps.concat([key]); saveConfig() }
    function unpinApp(key) { pinnedApps = pinnedApps.filter(id => entryKey(id) !== key); saveConfig() }
    function movePinned(key, toIndex) {
        const arr = pinnedApps.slice()
        let from = -1
        for (let i = 0; i < arr.length; i++) if (entryKey(arr[i]) === key) { from = i; break }
        if (from < 0) return
        const clamped = Math.max(0, Math.min(arr.length - 1, toIndex))
        if (clamped === from) return
        const item = arr.splice(from, 1)[0]
        arr.splice(clamped, 0, item)
        pinnedApps = arr
        saveConfig()
    }
    function pinnedIndexForKey(key) {
        for (let i = 0; i < pinnedApps.length; i++) if (entryKey(pinnedApps[i]) === key) return i
        return -1
    }

    // --- model: pinned + running-not-pinned ---
    property var dockEntries: {
        DesktopEntries.applications.values
        const toplevels = ToplevelManager.toplevels.values
        let byKey = ({})
        let order = []
        function makeItem(key, appId, pinned) {
            const e = lookupEntry(appId)
            const name = (e && e.name && e.name.length > 0) ? e.name : (""+appId)
            return { key: key, appId: appId, entry: e, name: name, iconSource: iconFor(e, appId), windows: [], pinned: pinned }
        }
        for (let i = 0; i < pinnedApps.length; i++) {
            const key = entryKey(pinnedApps[i])
            if (key === "" || byKey[key] !== undefined) continue
            byKey[key] = makeItem(key, pinnedApps[i], true); order.push(key)
        }
        for (let i = 0; i < toplevels.length; i++) {
            const t = toplevels[i]
            const key = entryKey(t.appId)
            if (key === "") continue
            if (byKey[key] === undefined) { byKey[key] = makeItem(key, t.appId, false); order.push(key) }
            byKey[key].windows.push(t)
        }
        return order.map(k => byKey[k])
    }

    // --- IPC ---
    IpcHandler {
        target: "dock"
        function toggle(): void { root.dockEnabled = !root.dockEnabled; root.saveConfig() }
        function enable(): void { root.dockEnabled = true; root.saveConfig() }
        function disable(): void { root.dockEnabled = false; root.saveConfig() }
        function autohideToggle(): void { root.autohide = !root.autohide; root.saveConfig() }
        function autohideOn(): void { root.autohide = true; root.saveConfig() }
        function autohideOff(): void { root.autohide = false; root.saveConfig() }
        function reload(): void { root.loadConfig() }
        function isEnabled(): bool { return root.dockEnabled }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        propagateComposedEvents: true
    }

    // ==========================================
    // PILL (mismo lenguaje visual que la statusbar)
    // ==========================================
    Item {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: revealed ? 8 : -(height + 14)
        visible: root.dockEnabled

        implicitWidth: row.implicitWidth + 32
        implicitHeight: root.pillHeight
        width: implicitWidth
        height: implicitHeight
        opacity: revealed ? 1.0 : 0.0

        Behavior on anchors.bottomMargin { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        RectangularShadow {
            anchors.fill: pillBg
            radius: pillBg.radius
            blur: 15
            color: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, 0.4)
        }

        // Borde degradado (igual que la statusbar)
        Rectangle {
            id: pillBg
            anchors.fill: parent
            radius: 12
            opacity: 0.85

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.primary }
                GradientStop { position: 1.0; color: Theme.on_primary }
            }

            // Fondo interno
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: parent.radius - anchors.margins
                color: Theme.background
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: root.dockEntries
                delegate: Item {
                    id: item
                    required property var modelData
                    required property int index
                    property var entry: modelData
                    property bool hovered: mouse.containsMouse
                    property bool active: {
                        const f = ToplevelManager.activeToplevel
                        if (!f) return false
                        for (let i=0;i<entry.windows.length;i++) if (entry.windows[i] === f) return true
                        return false
                    }
                    property bool dragging: dragState.active && dragState.key === entry.key

                    implicitWidth: root.itemSize
                    implicitHeight: root.itemSize
                    z: dragging ? 100 : 1

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: hovered || dragging ? Theme.primary : "transparent"
                        opacity: hovered || dragging ? 0.20 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }

                    Image {
                        id: iconImg
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: dragging ? -5 : -1
                        source: entry.iconSource
                        width: root.iconSize; height: root.iconSize
                        sourceSize.width: root.iconSize * 2; sourceSize.height: root.iconSize * 2
                        fillMode: Image.PreserveAspectFit
                        opacity: entry.windows.length > 0 ? 1.0 : 0.55
                        scale: (hovered || dragging) ? 1.10 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 120 } }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        width: item.active ? 16 : (entry.windows.length > 0 ? 5 : 0)
                        height: 4
                        radius: 2
                        color: Theme.primary
                        visible: entry.windows.length > 0
                        Behavior on width { NumberAnimation { duration: 120 } }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        property real pressX: 0
                        property bool dragArmed: false
                        property bool moved: false

                        onPressed: (ev) => {
                            if (ev.button !== Qt.LeftButton) return
                            pressX = ev.x
                            dragArmed = entry.pinned
                            moved = false
                        }
                        onPositionChanged: (ev) => {
                            if (!dragArmed || !entry.pinned) return
                            if (!(ev.buttons & Qt.LeftButton)) return
                            const dx = ev.x - pressX
                            if (!moved && Math.abs(dx) < 8) return
                            moved = true
                            dragState.active = true
                            dragState.key = entry.key
                            const globalX = item.mapToItem(row, ev.x, 0).x
                            const slot = Math.floor(globalX / (item.implicitWidth + row.spacing))
                            const clamped = Math.max(0, Math.min(root.pinnedApps.length - 1, slot))
                            const cur = root.pinnedIndexForKey(entry.key)
                            if (cur >= 0 && clamped !== cur) root.movePinned(entry.key, clamped)
                        }
                        onReleased: (ev) => {
                            if (dragState.key === entry.key) { dragState.active = false; dragState.key = "" }
                            dragArmed = false
                            if (moved) { moved = false; return }
                        }
                        onCanceled: {
                            if (dragState.key === entry.key) { dragState.active = false; dragState.key = "" }
                            dragArmed = false; moved = false
                        }
                        onClicked: (ev) => {
                            if (moved) return
                            if (ev.button === Qt.LeftButton) {
                                if (entry.windows.length === 0) {
                                    if (entry.entry) entry.entry.execute()
                                    else Quickshell.execDetached(["bash","-c", entry.appId])
                                } else if (entry.windows.length === 1) {
                                    entry.windows[0].activate()
                                } else {
                                    const f = ToplevelManager.activeToplevel
                                    let idx = -1
                                    for (let i=0;i<entry.windows.length;i++) if (entry.windows[i]===f) idx=i
                                    entry.windows[(idx+1)%entry.windows.length].activate()
                                }
                            } else if (ev.button === Qt.MiddleButton) {
                                if (entry.entry) entry.entry.execute()
                                else Quickshell.execDetached(["bash","-c", entry.appId])
                            } else if (ev.button === Qt.RightButton) {
                                contextMenu.showFor(item, entry)
                            }
                        }
                    }

                    ToolTip.visible: hovered && !contextMenu.visible && !dragState.active
                    ToolTip.text: entry.name + (entry.windows.length > 1 ? " ("+entry.windows.length+")" : "") + (entry.pinned ? " • arrastrá para mover" : "")
                    ToolTip.delay: 500
                }
            }
        }
    }

    // --- context menu ---
    PopupWindow {
        id: contextMenu
        property var targetEntry: null
        property var anchorItem: null
        visible: false
        color: "transparent"
        implicitWidth: menuBox.implicitWidth
        implicitHeight: menuBox.implicitHeight
        anchor.item: anchorItem
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.bottom: 8

        function showFor(item, entry) { anchorItem = item; targetEntry = entry; visible = true }
        function hide() { visible = false; targetEntry = null }

        Rectangle {
            id: menuBox
            implicitWidth: menuCol.implicitWidth + 16
            implicitHeight: menuCol.implicitHeight + 12
            radius: 10
            color: Theme.background
            border.color: Theme.primary
            border.width: 1

            Column {
                id: menuCol
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: {
                        if (!contextMenu.targetEntry) return []
                        const e = contextMenu.targetEntry
                        const items = []
                        if (e.pinned) items.push({label:"Desanclar", action:"unpin"})
                        else items.push({label:"Anclar al dock", action:"pin"})
                        if (e.pinned) {
                            items.push({label:"Mover a la izquierda", action:"left"})
                            items.push({label:"Mover a la derecha", action:"right"})
                        }
                        items.push({label: e.windows.length > 0 ? "Nueva ventana" : "Abrir", action:"launch"})
                        if (e.windows.length > 0) items.push({label:"Cerrar ventanas", action:"close"})
                        return items
                    }
                    delegate: Rectangle {
                        required property var modelData
                        width: 190; height: 30; radius: 6
                        color: ma.containsMouse ? Theme.primary : "transparent"
                        opacity: ma.containsMouse ? 0.20 : 1.0
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left; anchors.leftMargin: 10
                            text: modelData.label
                            color: Theme.primary
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        MouseArea {
                            id: ma; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                const e = contextMenu.targetEntry
                                const a = modelData.action
                                contextMenu.hide()
                                if (!e) return
                                if (a === "pin") root.pinApp(e.key)
                                else if (a === "unpin") root.unpinApp(e.key)
                                else if (a === "left") root.movePinned(e.key, Math.max(0, root.pinnedIndexForKey(e.key)-1))
                                else if (a === "right") root.movePinned(e.key, Math.min(root.pinnedApps.length-1, root.pinnedIndexForKey(e.key)+1))
                                else if (a === "launch") { if (e.entry) e.entry.execute(); else Quickshell.execDetached(["bash","-c", e.appId]) }
                                else if (a === "close") { const list = e.windows.slice(); for (let i=0;i<list.length;i++) list[i].close() }
                            }
                        }
                    }
                }
            }
        }
    }
}
