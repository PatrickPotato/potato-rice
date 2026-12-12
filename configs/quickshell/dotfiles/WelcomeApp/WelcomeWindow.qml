import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import qs.CustomTheme

FloatingWindow {
    id: root
    visible: false
    title: "Bienvenido a Dotfiles"
    implicitWidth: 850
    implicitHeight: 550

    // Re-read version.json every time the window is shown, so an update that
    // happened while the window was hidden is picked up.
    onVisibleChanged: {
        if (root.visible)
            versionFile.reload()
    }

    // If the compositor closes the window (the X button), make sure the
    // visibility flag is reset too. Otherwise the next IPC toggle would only
    // hide an already closed window and it could never be reopened.
    onClosed: root.visible = false

    // --- Guard property for the flatpak app ---
    property bool isHyprlandSettingsInstalled: false

    // --- Version read from the shipped version.json ---
    property string version: ""

    FileView {
        id: versionFile
        path: Quickshell.env("HOME") + "/.config/dotfiles/version.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                root.version = JSON.parse(this.text()).Version || ""
            } catch (e) {
                root.version = ""
            }
        }
        onLoadFailed: root.version = ""
    }

    // --- Check if flatpak is installed when window opens ---
    Process {
        command: ["bash", "-c", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-command-exists hyprmod"]
        running: root.visible
        
        stdout: StdioCollector {
            onStreamFinished: {
                console.log(this.text.trim())
                // The script echoes "0" if the app exists/is installed
                root.isHyprlandSettingsInstalled = (this.text.trim() === "0")
            }
        }
    }

    // Define a custom reusable styled MenuItem
    component DotfilesMenuItem: MenuItem {
        id: control
        
        contentItem: Text {
            text: control.text
            font.family: Theme.fontFamily
            font.pixelSize: 14
            // Invert colors on hover
            color: control.highlighted ? Theme.background : Theme.primary 
            verticalAlignment: Text.AlignVCenter
        }
        
        background: Rectangle {
            implicitWidth: 220
            implicitHeight: 36
            // Apply theme color on hover
            color: control.highlighted ? Theme.primary : "transparent"
            radius: 4
        }
    }

    component DotfilesMenuSeparator: MenuSeparator {
        contentItem: Rectangle {
            implicitWidth: 200
            implicitHeight: 1
            color: Theme.primary
            opacity: 0.3 // Dim the line so it doesn't distract from text
        }
    }

    color: Theme.background

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ==========================================
        // TRADITIONAL MENU BAR
        // ==========================================
        MenuBar {
            Layout.fillWidth: true
            Layout.margins: 10
            background: Rectangle {
                color: Theme.primary
                border.color: Theme.primary
                radius: 8
            }

            // --- SETTINGS MENU ---
            Menu {
                title: qsTr("Ajustes")
                font.family: Theme.fontFamily
                font.pixelSize: 14
                padding:8

                enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutQuad } }
                exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 150; easing.type: Easing.InQuad } }

                DotfilesMenuItem { 
                    text: qsTr("Entrada");
                    onClicked: {
                        Quickshell.execDetached(["gnome-text-editor", Quickshell.env("HOME") + "/.config/hypr/input.lua"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Gestos");
                    onClicked: {
                        Quickshell.execDetached(["gnome-text-editor", Quickshell.env("HOME") + "/.config/hypr/gestures.lua"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Monitores");
                    onClicked: { 
                        // Quickshell.execDetached(["gnome-text-editor", Quickshell.env("HOME") + "/.config/hypr/monitors.lua"])
                        Quickshell.execDetached(["nwg-displays"]) 
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Red");
                    onClicked: { 
                        Quickshell.execDetached(["kitty", "--class", "dotfiles-floating", "-e", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-network"])
                    }
                }    
                DotfilesMenuItem { 
                    text: qsTr("Bluetooth");
                    onClicked: { 
                        Quickshell.execDetached(["blueman-manager"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Fondo de pantalla");
                    onClicked: { 
                        Quickshell.execDetached(["bash", "-c", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-wallpaper-app"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Tema");
                    onClicked: { 
                        Quickshell.execDetached(["nwg-look"])
                    }
                }
                DotfilesMenuSeparator {}
                DotfilesMenuItem { 
                    text: qsTr("Barra lateral");
                    onClicked: {
                        Quickshell.execDetached(["qs", "ipc", "call", "sidebar", "toggle"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Ajustes de Dotfiles");
                    onClicked: {
                        Quickshell.execDetached(["qs", "-p", Quickshell.env("HOME") + "/.local/share/dotfiles-settings/quickshell", "ipc", "call", "settings", "toggle"])
                    }
                }
                DotfilesMenuItem { 
                    text: root.isHyprlandSettingsInstalled ? qsTr("HyprMod") : qsTr("Instalar HyprMod")
                    onClicked: { 
                        if (root.isHyprlandSettingsInstalled) {
                            Quickshell.execDetached(["hyprmod"])
                        } else {
                            Quickshell.execDetached(["kitty", "--class", "dotfiles-floating", "-e", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-install-hyprmod"])
                        }
                    }
                }
                background: Rectangle {
                    implicitWidth: 220
                    color: Theme.background
                    border.color: Theme.primary
                    border.width: 1
                    radius: 8
                }
            }

            // --- System MENU ---
            Menu {
                title: qsTr("Sistema")
                font.family: Theme.fontFamily
                font.pixelSize: 14
                padding:8
                
                enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutQuad } }
                exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 150; easing.type: Easing.InQuad } }

                DotfilesMenuItem { 
                    text: qsTr("Gestor de pantalla");
                    onClicked: { 
                        Quickshell.execDetached(["kitty", "--class", "dotfiles-floating", "-e", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-install-sddm"]) 
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Applet del gestor de redes");
                    onClicked: { 
                        Quickshell.execDetached(["bash", "-c", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-toggle-nmapplet"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Cambiar shell");
                    onClicked: { 
                        Quickshell.execDetached(["kitty", "--class", "dotfiles-floating", "-e", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-change-shell"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Información del sistema") 
                    onClicked: { 
                        Quickshell.execDetached(["bash", "-c", Quickshell.env("HOME") + "/.config/dotfiles/scripts/dotfiles-hyprsysteminfo"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Abrir carpeta .mydotfiles") 
                    onClicked: { 
                        // Opens the dotfiles folder in the filemanager
                        // configured in the dotfiles settings.
                        Quickshell.execDetached(["bash", "-c", "$(cat ~/.config/dotfiles/settings/filemanager) ~/.mydotfiles"])
                    }
                }
                DotfilesMenuItem { 
                    text: qsTr("Abrir carpeta de copias de seguridad") 
                    onClicked: { 
                        // Opens the dotfiles backup folder in the filemanager
                        // configured in the dotfiles settings.
                        Quickshell.execDetached(["bash", "-c", "$(cat ~/.config/dotfiles/settings/filemanager) ~/.mydotfiles/backups"])
                    }
                }
                DotfilesMenuSeparator {}
                DotfilesMenuItem { 
                    text: qsTr("Salir de Hyprland") 
                    onClicked: {
                        Quickshell.execDetached(["bash", "-c", "qs ipc call power toggle"])
                    }
                }

                background: Rectangle {
                    implicitWidth: 220
                    color: Theme.background
                    border.color: Theme.primary
                    border.width: 1
                    radius: 8
                }
            }

            // --- HELP MENU ---
            Menu {
                title: qsTr("Ayuda")
                font.family: Theme.fontFamily
                font.pixelSize: 14
                padding:8
                
                enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutQuad } }
                exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 150; easing.type: Easing.InQuad } }

                DotfilesMenuItem { text: qsTr("Página principal de Hyprland"); onClicked: {
                    Quickshell.execDetached(["xdg-open", "https://hypr.land"])
                    }
                }
                DotfilesMenuItem { text: qsTr("Wiki de Hyprland"); onClicked: {
                    Quickshell.execDetached(["xdg-open", "https://wiki.hypr.land"])
                    }
                }
                DotfilesMenuItem { text: qsTr("Documentación de Quickshell"); onClicked: {
                    Quickshell.execDetached(["xdg-open", "https://quickshell.org"])
                    }
                }
                DotfilesMenuSeparator {}
                DotfilesMenuItem { text: qsTr("Actualizar el sistema"); onClicked: {
                    Quickshell.execDetached(["xdg-open", "https://wiki.archlinux.org/title/System_maintenance#Upgrading_the_system"])
                    }
                }

                background: Rectangle {
                    implicitWidth: 180
                    color: Theme.background
                    border.color: Theme.primary
                    radius: 8
                }
            }

            // --- UNIVERSAL STYLING FOR ALL MENUS ---
            delegate: MenuBarItem {
                id: menuBarItem
                contentItem: Text {
                    text: menuBarItem.text
                    font.pixelSize: 14
                    font.family: Theme.fontFamily
                    color: Theme.on_primary
                    horizontalAlignment: Text.AlignLeft
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: "transparent"
                    radius: Theme.on_primary
                }
            }
        }

        // ==========================================
        // MAIN CONTENT AREA
        // ==========================================
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "transparent"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                // --- MAIN HERO SECTION --- 
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 5
                    Layout.topMargin: 20

                    Image {
                        Layout.alignment: Qt.AlignHCenter
                        source: "../shared/dotfiles.svg"
                        sourceSize.width: 100 
                        sourceSize.height: 100
                        width: 100
                        height: 100
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Bienvenido a Dotfiles"
                        font.family: Theme.fontFamily
                        font.pixelSize: 28
                        font.bold: true
                        color: Theme.on_background
                        Layout.bottomMargin: 0
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Versión " + root.version
                        visible: root.version !== ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: Theme.on_background
                        Layout.bottomMargin: 10
                    }

                    // Action Buttons
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 15

                        Button {
                            text: "Ajustes de Dotfiles"
                            onClicked: {
                                Quickshell.execDetached(["qs", "-p", Quickshell.env("HOME") + "/.local/share/dotfiles-settings/quickshell", "ipc", "call", "settings", "toggle"])
                            }
                            background: Rectangle {
                                color: "transparent"
                                radius: 10
                                border.color: Theme.primary
                            }
                            contentItem: Text {
                                text: parent.text
                                font.family: Theme.fontFamily
                                color: Theme.primary
                                padding: 8
                            }
                        }

                        // --- VISIBILITY BOUND TO GUARD PROPERTY ---
                        Button {
                            text: "HyprMod"
                            visible: root.isHyprlandSettingsInstalled 
                            
                            onClicked: {
                                Quickshell.execDetached(["hyprmod"])
                            }
                            background: Rectangle {
                                color: "transparent"
                                radius: 10
                                border.color: Theme.primary
                            }
                            contentItem: Text {
                                text: parent.text
                                font.family: Theme.fontFamily
                                color: Theme.primary
                                padding: 8
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true } // Spacer

                // --- KEYBINDINGS GRID ---
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8

                    Repeater {
                        model: ListModel {
                            ListElement { keys: "Super + Enter"; desc: "para abrir la terminal" }
                            ListElement { keys: "Super + B"; desc: "para abrir el navegador" }
                            ListElement { keys: "Super + Q"; desc: "para cerrar la ventana activa" }
                            ListElement { keys: "Super + CTRL + Enter"; desc: "para abrir el lanzador de aplicaciones" }
                            ListElement { keys: "Super + CTRL + S"; desc: "para abrir la barra lateral" }
                            ListElement { keys: "Super + CTRL + W"; desc: "para elegir un fondo de pantalla" }
                        }
                        
                        delegate: RowLayout {
                            spacing: 15
                            
                            Text {
                                text: model.keys
                                color: Theme.primary
                                font.family: Theme.fontFamily
                                font.bold: true
                                font.pixelSize: 13
                                Layout.preferredWidth: 120
                                horizontalAlignment: Text.AlignRight
                            }
                            
                            Text {
                                text: model.desc
                                color: Theme.on_background
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                Layout.preferredWidth: 240
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 15
                        spacing: 8

                        Button {
                            text: "Entrada"

                            onClicked: {
                                Quickshell.execDetached(["gnome-text-editor", Quickshell.env("HOME") + "/.config/hypr/input.lua"])
                            }

                            background: Rectangle {
                                color: "transparent"
                                border.color: Theme.primary
                                radius: 10
                            }
                            contentItem: Text {
                                text: parent.text
                                font.family: Theme.fontFamily
                                color: Theme.primary
                                padding: 8
                            }
                        }

                        Button {
                            text: "Monitores"

                            onClicked: {
                                Quickshell.execDetached(["nwg-displays"])
                            }

                            background: Rectangle {
                                color: "transparent"
                                border.color: Theme.primary
                                radius: 10
                            }
                            contentItem: Text {
                                text: parent.text
                                font.family: Theme.fontFamily
                                color: Theme.primary
                                padding: 8
                            }
                        }

                        Button {
                            text: "Todos los atajos"

                            onClicked: {
                                Quickshell.execDetached(["bash", "-c", Quickshell.env("HOME") + "/.config/hypr/scripts/keybindings.sh"])
                            }

                            background: Rectangle {
                                color: "transparent"
                                border.color: Theme.primary
                                radius: 10
                            }
                            contentItem: Text {
                                text: parent.text
                                font.family: Theme.fontFamily
                                color: Theme.primary
                                padding: 8
                            }
                        }
                    }
                }
                
                Item { Layout.fillHeight: true } 

                // ==========================================
                // BOTTOM BAR
                // ==========================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 10

                    // --- CLOSE BUTTON (Left Side) ---
                    Button {
                        text: "Cerrar"

                        background: Rectangle {
                            color: "transparent"
                            border.color: Theme.primary
                            border.width: 1
                            radius: 6
                        }

                        contentItem: Text {
                            text: parent.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.primary
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            padding: 4
                            leftPadding: 10
                            rightPadding: 10
                        }

                        onClicked: root.visible = false
                    }

                    // --- NEW TOGGLE BUTTON (Left Side) ---
                    Button {
                        text: "Alternar mosaico/flotante"
                        
                        // Styled to be slightly smaller and compact
                        background: Rectangle {
                            color: "transparent"
                            border.color: Theme.primary
                            border.width: 1
                            radius: 6
                        }
                        
                        contentItem: Text {
                            text: parent.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 12 // Smaller text size
                            color: Theme.primary
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            padding: 4
                            leftPadding: 10
                            rightPadding: 10
                        }
                        
                        onClicked: {
                            // Hyprland with Lua dispatchers ignores the plain
                            // "togglefloating" string, so branch on usingLua the
                            // same way the overview and statusbar modules do.
                            if (Hyprland.usingLua)
                                Hyprland.dispatch("hl.dsp.window.float({ action = 'toggle' })")
                            else
                                Hyprland.dispatch("togglefloating")
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: qsTr("Mostrar al iniciar")
                        color: Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Switch {
                        id: autostartSwitch
                        Layout.alignment: Qt.AlignVCenter
                        
                        implicitWidth: 48
                        implicitHeight: 26

                        property bool ready: false

                        Process {
                            command: ["bash", "-c", "test -f ~/.cache/dotfiles-welcome-autostart && echo exists || echo missing"]
                            running: root.visible
                            stdout: StdioCollector {
                                onStreamFinished: {
                                    let output = this.text.trim()
                                    if (output === "exists") {
                                        autostartSwitch.checked = false 
                                    } else if (output === "missing") {
                                        autostartSwitch.checked = true  
                                    }
                                    autostartSwitch.ready = true
                                }
                            }
                        }

                        indicator: Rectangle {
                            implicitWidth: 48
                            implicitHeight: 26
                            radius: 13
                            
                            color: autostartSwitch.checked ? Theme.primary : Theme.background
                            border.color: Theme.primary
                            border.width: 1

                            Rectangle {
                                x: autostartSwitch.checked ? parent.width - width - 2 : 2
                                y: 2
                                width: 22
                                height: 22 
                                radius: 11
                                color: autostartSwitch.checked ? Theme.background : Theme.on_primary
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                        }

                        onClicked: {
                            if (!ready) return;
                            if (checked) {
                                Quickshell.execDetached(["rm", "-f", Quickshell.env("HOME") + "/.cache/dotfiles-welcome-autostart"])
                            } else {
                                Quickshell.execDetached(["touch", Quickshell.env("HOME") + "/.cache/dotfiles-welcome-autostart"])
                            }
                        }
                    }
                }                
            }
        }
    }
}
