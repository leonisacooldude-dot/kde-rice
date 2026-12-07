// Reply card: drops out of the bar when you click a chat notification (Config.notifReplyApps).
// Type and press Enter (or Send). Esc / click outside closes. "Open" just opens the chat.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.components
import qs.services

PanelWindow {
    id: win
    readonly property var n: Notifs.replyTo
    screen: Notifs.replyScreen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "qsbar-reply"

    function send() {
        const text = input.text;
        if (text.trim() === "") return;
        const n = win.n;
        Notifs.closeReply();
        Notifs.reply(n, text);
    }

    MouseArea { anchors.fill: parent; onClicked: Notifs.closeReply() }

    RectangularShadow {   // accent bloom, like the Spotify glow
        anchors.fill: card
        radius: card.radius
        blur: 60
        spread: 2
        color: Config.accent
        opacity: 0.3
    }

    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        y: Config.screenMargin + Config.barHeight + 6
        width: 480
        height: col.implicitHeight + 36
        radius: 18
        color: Config.panelBg
        border.color: Qt.alpha(Config.accent, 0.4)
        border.width: 1
        MouseArea { anchors.fill: parent }   // swallow clicks

        // Drop out of the bar.
        transform: Translate { id: drop; y: -24 }
        opacity: 0
        Component.onCompleted: { dropIn.start(); fadeIn.start(); }
        NumberAnimation { id: dropIn; target: drop; property: "y"; to: 0; duration: 240; easing.type: Easing.OutBack }
        NumberAnimation { id: fadeIn; target: card; property: "opacity"; to: 1; duration: 160 }

        Column {
            id: col
            x: 20; y: 18
            width: parent.width - 40
            spacing: 12

            // Header: icon · app · time · close
            Item {
                width: parent.width
                height: 28
                AppIcon {
                    id: appIcon
                    width: 26; height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    source: Notifs.appIconFor(win.n)
                    name: win.n?.appName ?? ""
                }
                Text {
                    anchors.left: appIcon.right
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifs.appLabel(win.n) + "   " + Notifs.ago(win.n)
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 1
                }
                IconButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: Config.iClose
                    size: 13
                    color: Config.textDim
                    onClicked: Notifs.closeReply()
                }
            }

            // Sender picture + message
            Row {
                width: parent.width
                spacing: 12
                ClippingRectangle {
                    id: pic
                    visible: (win.n?.image ?? "") !== ""
                    width: 40; height: 40; radius: 20
                    color: Config.pillBg
                    Image {
                        anchors.fill: parent
                        source: win.n?.image ?? ""
                        sourceSize: Qt.size(80, 80)
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                Column {
                    width: parent.width - (pic.visible ? pic.width + 12 : 0)
                    spacing: 6
                    Text {
                        width: parent.width
                        text: win.n?.summary ?? ""
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: win.n?.body ?? ""
                        textFormat: Text.StyledText
                        color: Config.text
                        opacity: 0.88
                        font.family: Config.font
                        font.pixelSize: Config.fontSize
                        lineHeight: 1.2
                        wrapMode: Text.Wrap
                        maximumLineCount: 8
                        elide: Text.ElideRight
                    }
                }
            }

            // Reply box + Send
            Row {
                width: parent.width
                spacing: 8
                Rectangle {
                    width: parent.width - sendBtn.width - 8
                    height: 38
                    radius: 9
                    color: Config.pillBg
                    border.color: input.activeFocus ? Config.accent : Config.pillBorder
                    Text {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "reply to " + (win.n?.summary ?? "") + "…"
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize
                        width: parent.width - 24
                        elide: Text.ElideRight
                    }
                    TextInput {
                        id: input
                        x: 12; width: parent.width - 24
                        anchors.verticalCenter: parent.verticalCenter
                        color: Config.text
                        selectionColor: Qt.alpha(Config.accent, 0.4)
                        font.family: Config.font
                        font.pixelSize: Config.fontSize
                        clip: true
                        focus: true
                        Keys.onReturnPressed: win.send()
                        Keys.onEnterPressed: win.send()
                        Keys.onEscapePressed: Notifs.closeReply()
                    }
                }
                Rectangle {
                    id: sendBtn
                    width: sendRow.implicitWidth + 24
                    height: 38
                    radius: 9
                    color: sendMouse.containsMouse ? Qt.lighter(Config.accent, 1.1) : Config.accent
                    opacity: input.text.trim() === "" ? 0.5 : 1
                    Row {
                        id: sendRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: Config.iSend; color: Config.accentText; font.family: Config.font; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: "Send"; color: Config.accentText; font.family: Config.font; font.pixelSize: Config.fontSize; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: sendMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.send()
                    }
                }
            }

            // How it gets there, and a plain "open" for when you'd rather not reply here.
            Item {
                width: parent.width
                height: 16
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.n?.hasInlineReply ? "Enter sends"
                        : Config.notifReplyAutoSend ? "Enter: opens the chat, pastes and sends"
                        : "Enter: opens the chat and pastes; you press Enter there"
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 3
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "open chat"
                    color: Config.accent
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 2
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const n = win.n;
                            Notifs.closeReply();
                            Notifs.invokeDefault(n);
                            KWin.activateApp(Notifs.chatApp(n));
                            Notifs.dismiss(n);
                        }
                    }
                }
            }
        }
    }
}
