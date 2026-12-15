//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import "WelcomeApp"
import "PowerApp"
import "SidebarApp"
import "WallpaperApp"
import "StatusbarApp"
import "PaletteApp"
import "EdgeApp"
import "DockApp"
import "CustomTheme"

ShellRoot {
    // Test IPC tools: qs ipc show

    IpcHandler {
        target: "theme-manager"

        function reload(): void {
            Theme.reloadTheme()
        }
    }

    IpcHandler {
        target: "welcome"

        function toggle(): void {
            welcomeWindow.visible = !welcomeWindow.visible
        }

        function open(): void {
            welcomeWindow.visible = true
        }

        function close(): void {
            welcomeWindow.visible = false
        }

        function isOpen(): bool {
            return welcomeWindow.visible
        }
    }

    WelcomeWindow {
        id: welcomeWindow
    }

    PowerWindow {}
    SidebarWindow {
        id: sidebarWindow
        activationHeld: edgeActivation.rightHovered
    }
    WallpaperWindow {
        id: wallpaperWindow
        activationHeld: edgeActivation.leftHovered
    }
    VideoWallpaperWindow {}
    PaletteWindow {}
    StatusbarWindow {
        id: statusbarWindow
        activationHeld: edgeActivation.topHovered
    }

    Dock {}

    EdgeActivation {
        id: edgeActivation

        // Al activar una interfaz desde su borde, cerrar primero las otras dos:
        // así nunca quedan dos abiertas a la vez y el cambio no parpadea.
        onTopTriggered: {
            wallpaperWindow.isOpen = false
            sidebarWindow.isOpen = false
            statusbarWindow.openFromEdge()
        }
        onRightTriggered: {
            wallpaperWindow.isOpen = false
            statusbarWindow.closeFromEdge()
            sidebarWindow.isOpen = true
        }
        onLeftTriggered: {
            sidebarWindow.isOpen = false
            statusbarWindow.closeFromEdge()
            wallpaperWindow.isOpen = true
        }
    }
}
