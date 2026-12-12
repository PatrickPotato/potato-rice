//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import "WelcomeApp"
import "PowerApp"
import "SidebarApp"
import "WallpaperApp"
import "StatusbarApp"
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
    SidebarWindow {}
    WallpaperWindow {}
    StatusbarWindow {}
}
