// An app's icon, or its first letter on a tinted circle if it has none.
import QtQuick
import Quickshell.Widgets
import qs

ClippingRectangle {
    id: root
    property string source: ""
    property string name: ""
    radius: width / 2
    color: img.status === Image.Ready ? "transparent" : Qt.alpha(Config.accent, 0.25)
    Text {
        anchors.centerIn: parent
        visible: img.status !== Image.Ready
        text: (root.name || "?").charAt(0).toUpperCase()
        color: Config.accent
        font.family: Config.font
        font.pixelSize: root.height * 0.55
        font.bold: true
    }
    Image {
        id: img
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(root.width * 2, root.height * 2)
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
    }
}
