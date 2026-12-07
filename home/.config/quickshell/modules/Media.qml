// Now playing: spinning cover, scrolling "Artist - Title", prev/play/next.
// Click the cover or the title: the mini player with lyrics (MediaCard.qml).
// Hidden when nothing is playing via MPRIS.
import QtQuick
import Quickshell.Widgets
import qs
import qs.components
import qs.services

Pill {
    id: root
    property var barScreen: null
    padding: 4
    spacing: 4

    readonly property var player: Player.player   // services/Player.qml picks which one
    readonly property string song: !player ? "" :
        player.trackArtist ? `${player.trackArtist} - ${player.trackTitle}` : (player.trackTitle || player.identity)
    readonly property bool cardOpen: Player.open && !Player.closing
    visible: player !== null
    onScrolled: wheel => { if (player) wheel.angleDelta.y > 0 ? player.previous() : player.next() }

    function openCard() { Player.toggle(barScreen, Config.screenMargin + mapToItem(null, width, 0).x); }

    ClippingRectangle {
        id: art
        width: Config.pillHeight - 8; height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        color: Config.hover
        Text {
            anchors.centerIn: parent
            text: Config.iMusic
            color: Config.textDim
            font.family: Config.font
            font.pixelSize: 11
        }
        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 64; sourceSize.height: 64
            asynchronous: true
        }
        NumberAnimation on rotation {
            from: 0; to: 360; duration: 9000
            loops: Animation.Infinite
            running: true
            paused: !(root.player?.isPlaying ?? false)
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openCard()
        }
    }

    // Title on the left, cava visualiser filling whatever space the title leaves (at least visMin px).
    Item {
        width: Config.mediaTextWidth
        height: title.implicitHeight
        anchors.verticalCenter: parent.verticalCenter
        readonly property int visMin: Config.mediaVisualiser ? 36 : 0
        readonly property int visW: !Config.mediaVisualiser ? 0 :
            Math.max(visMin, width - Math.ceil(title.textWidth) - 10)

        Marquee {
            id: title
            width: parent.width - parent.visW - (parent.visW > 0 ? 8 : 0)
            anchors.verticalCenter: parent.verticalCenter
            text: root.song
            color: titleMouse.containsMouse || root.cardOpen ? Config.accent : Config.text
            MouseArea {
                id: titleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openCard()
            }
        }

        Visualiser {
            visible: parent.visW > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: parent.visW
            height: Config.pillHeight - 10
        }
    }

    IconButton { glyph: Config.iPrev; size: 13; onClicked: root.player?.previous() }
    IconButton {
        glyph: root.player?.isPlaying ? Config.iPause : Config.iPlay
        size: 13
        onClicked: root.player?.togglePlaying()
    }
    IconButton { glyph: Config.iNext; size: 13; onClicked: root.player?.next() }
}
