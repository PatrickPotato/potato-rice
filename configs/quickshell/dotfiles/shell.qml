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
    SidebarWindow { id: sidebarWindow }
    WallpaperWindow { id: wallpaperWindow }
    VideoWallpaperWindow {}
    PaletteWindow {}
    StatusbarWindow { id: statusbarWindow }

    EdgeActivation {
        onTopTriggered: statusbarWindow.openFromEdge()
        onRightTriggered: sidebarWindow.isOpen = true
        onLeftTriggered: wallpaperWindow.isOpen = true
    }
}
