// Icon + title of the focused window.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.components
import qs.services

Pill {
    id: root
    centered: false
    padding: 10

    readonly property var entry: KWin.desktopFile !== "" ? DesktopEntries.byId(KWin.desktopFile)
                                : KWin.appClass !== "" ? DesktopEntries.heuristicLookup(KWin.appClass) : null
    readonly property string iconSource: entry ? Quickshell.iconPath(entry.icon, true) : ""

    Item {
        implicitWidth: 16; implicitHeight: 16
        anchors.verticalCenter: parent.verticalCenter
        IconImage {
            anchors.fill: parent
            visible: root.iconSource !== ""
            source: root.iconSource
        }
        Text {
            anchors.centerIn: parent
            visible: root.iconSource === ""
            text: KWin.title === "" ? Config.iDesktop : Config.iWindow
            color: Config.textDim
            font.family: Config.font
            font.pixelSize: Config.iconSize - 1
        }
    }

    Text {
        width: Math.max(0, root.width - root.padding * 2 - 16 - root.spacing)
        anchors.verticalCenter: parent.verticalCenter
        text: KWin.title === "" ? "Desktop" : KWin.title
        color: KWin.title === "" ? Config.textDim : Config.text
        elide: Text.ElideRight
        font.family: Config.font
        font.pixelSize: Config.fontSize
    }
}
