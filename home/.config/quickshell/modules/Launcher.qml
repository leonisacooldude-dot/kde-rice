import QtQuick
import Quickshell
import qs
import qs.components

Pill {
    padding: 3
    IconButton {
        glyph: Config.iLauncher
        color: Config.accent
        onClicked: Quickshell.execDetached(Config.cmdLauncher)
    }
}
