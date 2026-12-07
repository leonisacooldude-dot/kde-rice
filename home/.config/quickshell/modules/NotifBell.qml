// Bell with the number of notifications. Click: notification centre · right-click: Do not disturb.
import QtQuick
import qs
import qs.components
import qs.services

Pill {
    id: root
    property var barScreen
    padding: 3
    border.color: Notifs.count > 0 && !Notifs.dnd ? Qt.alpha(Config.accent, 0.45) : Config.pillBorder
    color: Notifs.count > 0 && !Notifs.dnd ? Qt.alpha(Config.accent, 0.14) : Config.pillBg

    IconButton {
        glyph: Notifs.dnd ? Config.iDnd : Notifs.count > 0 ? Config.iBell : Config.iBellOutline
        label: Notifs.count > 0 ? String(Notifs.count) : ""
        color: Notifs.dnd ? Config.textDim : Notifs.count > 0 ? Config.accent : Config.text
        onClicked: m => {
            if (m.button === Qt.RightButton) Notifs.dnd = !Notifs.dnd;
            else Notifs.toggleCentre(root.barScreen);
        }
    }
}
