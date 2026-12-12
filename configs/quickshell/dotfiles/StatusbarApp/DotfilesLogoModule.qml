import Quickshell
import QtQuick

// Logo de dotfiles -> alterna la barra lateral por IPC.
BarButton {
    visible: false
    iconSrc: Quickshell.env("HOME") + "/.config/dotfiles/assets/dotfiles.svg"
    colorize: false
    onClicked: {
        Quickshell.execDetached(["qs", "ipc", "call", "sidebar", "toggle"])
    }
}
