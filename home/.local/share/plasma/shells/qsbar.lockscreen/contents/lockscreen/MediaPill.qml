// Now-playing pill: album art, song, artist, previous / play-pause / next.
// Uses Plasma's MPRIS model, so it follows the same player as the Plasma media widget.
import QtQuick
import QtQuick.Effects
import org.kde.plasma.private.mpris as Mpris

Item {
    id: root
    property color textColor
    property color dimColor
    property color accent
    property color accentText
    property color panel
    property color border_
    property string fontName
    signal used()   // a button was pressed (keeps the prompt from fading)

    function glyph(cp) { return String.fromCodePoint(cp); }

    visible: players.count > 0
    width: visible ? 380 : 0
    height: 56

    Repeater {
        id: players
        model: Mpris.MultiplexerModel { }

        Rectangle {
            id: pill
            required property var model
            width: root.width
            height: root.height
            radius: height / 2
            color: Qt.alpha(root.panel, 0.72)
            border.width: 1
            border.color: root.border_
            readonly property bool playing: model.playbackStatus === Mpris.PlaybackStatus.Playing

            // Album art, round, spins slowly while playing like a record.
            Item {
                id: artBox
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40
                Rectangle { anchors.fill: parent; radius: 20; color: Qt.alpha(root.accent, 0.2) }
                Text {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: root.glyph(0xF075A)   // music-note
                    color: root.accent
                    font.family: root.fontName
                    font.pixelSize: 20
                }
                Image {
                    id: art
                    anchors.fill: parent
                    source: pill.model.artUrl
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(80, 80)
                    visible: false
                }
                Item {
                    id: artMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: 20; color: "black" }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: art
                    visible: art.status === Image.Ready
                    maskEnabled: true
                    maskSource: artMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                    RotationAnimator on rotation { from: 0; to: 360; duration: 12000; loops: Animation.Infinite; running: pill.playing }
                }
            }

            Column {
                anchors.left: artBox.right
                anchors.leftMargin: 12
                anchors.right: buttons.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: pill.model.track || pill.model.identity
                    color: root.textColor
                    font.family: root.fontName
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: pill.model.artist || pill.model.identity
                    color: root.dimColor
                    font.family: root.fontName
                    font.pixelSize: 12
                }
            }

            Row {
                id: buttons
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                enabled: pill.model.canControl
                MediaButton { glyphCode: 0xF04AE; enabled: pill.model.canGoPrevious; onClicked: pill.model.container.Previous() }      // skip-previous
                MediaButton { glyphCode: pill.playing ? 0xF03E4 : 0xF040A; big: true; onClicked: pill.model.container.PlayPause() }   // pause / play
                MediaButton { glyphCode: 0xF04AD; enabled: pill.model.canGoNext; onClicked: pill.model.container.Next() }             // skip-next
            }
        }
    }

    component MediaButton: Rectangle {
        id: mb
        property int glyphCode
        property bool big: false
        signal clicked()
        width: big ? 40 : 34; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        opacity: enabled ? 1 : 0.35
        color: big ? root.accent : (mbMouse.containsMouse ? Qt.alpha(root.accent, 0.25) : "transparent")
        Text {
            anchors.centerIn: parent
            text: root.glyph(mb.glyphCode)
            color: mb.big ? root.accentText : root.textColor
            font.family: root.fontName
            font.pixelSize: mb.big ? 22 : 20
        }
        MouseArea {
            id: mbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { root.used(); mb.clicked(); }
        }
    }
}
