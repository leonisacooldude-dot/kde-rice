// Only there while Hey Odysseus is muted (mic closed). Click: listen again.
import QtQuick
import qs
import qs.components
import qs.services

Pill {
    visible: Voice.muted
    padding: 3
    IconButton {
        glyph: Config.iMicOff
        color: Config.textDim
        onClicked: Voice.toggleMute()
    }
}
