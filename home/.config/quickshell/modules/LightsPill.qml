// Bulb icon in the colour the lights are now (dim outline when they're off).
// Left click: all on/off · right click: the lights card · scroll: brightness.
import QtQuick
import qs
import qs.components
import qs.services

Pill {
    id: root
    property var barScreen: null
    visible: Config.lightsInBar && Lights.bulbs.length > 0
    padding: 3
    onScrolled: w => Lights.nudge(w.angleDelta.y > 0)

    IconButton {
        id: btn
        glyph: Lights.anyOn ? Config.iBulb : Config.iBulbOff
        color: Lights.anyOn ? Lights.colour : Config.textDim
        label: hovered && Lights.anyOn ? Math.max(...Lights.bulbs.filter(b => b.on).map(b => b.bright)) + "%" : ""
        onClicked: m => {
            if (m.button === Qt.RightButton) Lights.toggleCard(root.barScreen, Config.screenMargin + root.mapToItem(null, root.width, 0).x);
            else Lights.toggleAll();
        }
        onScrolled: w => Lights.nudge(w.angleDelta.y > 0)
    }
}
