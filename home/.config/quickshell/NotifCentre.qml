// Notification centre: slides in on the right, grouped by app.
// Open with the bell in the bar (or `qs ipc call notifications toggle`). Esc / click outside closes.
// Click a notification to open it (chat apps get the reply card) · × dismisses it.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs
import qs.components
import qs.services

PanelWindow {
    id: win
    screen: Notifs.centreScreen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "qsbar-notifications"

    // Notifications grouped by app, newest group first.
    readonly property var groups: {
        const out = [];
        const byApp = {};
        for (const n of Notifs.list) {
            const key = Notifs.appLabel(n);
            if (!byApp[key]) { byApp[key] = { app: key, items: [] }; out.push(byApp[key]); }
            byApp[key].items.push(n);
        }
        return out;
    }

    MouseArea { anchors.fill: parent; onClicked: Notifs.centreOpen = false }   // click outside closes

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Notifs.centreOpen = false
    }

    RectangularShadow {
        anchors.fill: panel
        radius: panel.radius
        blur: 40
        color: "#000000"
        opacity: 0.45
    }

    Rectangle {
        id: panel
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: Config.screenMargin + Config.barHeight + Config.gap
        anchors.rightMargin: Config.screenMargin
        anchors.bottomMargin: Config.screenMargin
        width: Config.notifCentreWidth
        radius: 14
        color: Config.panelBg
        border.color: Config.pillBorder
        border.width: 1
        MouseArea { anchors.fill: parent }   // swallow clicks so they don't close

        // Slide in.
        transform: Translate { id: slide; x: Config.notifCentreWidth + 20 }
        Component.onCompleted: slideIn.start()
        NumberAnimation { id: slideIn; target: slide; property: "x"; to: 0; duration: 220; easing.type: Easing.OutCubic }

        // ── Header ──
        Column {
            id: header
            x: 16; y: 16
            width: parent.width - 32
            spacing: 10

            Row {
                spacing: 8
                Text {
                    text: "Notifications"
                    color: Config.text
                    font.family: Config.font
                    font.pixelSize: 15
                    font.bold: true
                }
                Text {
                    anchors.baseline: parent.children[0].baseline
                    text: Notifs.count
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 1
                }
            }

            Item {
                width: parent.width
                height: 30
                Pill {
                    padding: 3
                    color: Notifs.dnd ? Qt.alpha(Config.accent, 0.2) : Config.pillBg
                    IconButton {
                        glyph: Config.iDnd
                        label: "Do not disturb"
                        color: Notifs.dnd ? Config.accent : Config.text
                        onClicked: Notifs.dnd = !Notifs.dnd
                    }
                }
                Pill {
                    anchors.right: parent.right
                    padding: 3
                    visible: Notifs.count > 0
                    IconButton {
                        glyph: Config.iTrash
                        label: "Clear all"
                        onClicked: Notifs.clearAll()
                    }
                }
            }

            Rectangle {   // Do not disturb banner
                visible: Notifs.dnd
                width: parent.width
                height: dndText.implicitHeight + 16
                radius: 8
                color: Config.accent
                Text {
                    id: dndText
                    x: 10; y: 8
                    width: parent.width - 20
                    wrapMode: Text.WordWrap
                    text: "Do not disturb is on. New notifications wait here quietly (urgent ones still show)."
                    color: Config.accentText
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 2
                }
            }
        }

        // ── Empty ──
        Column {
            anchors.centerIn: parent
            visible: Notifs.count === 0
            spacing: 8
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Config.g(0xF0E1E)   // check
                color: Config.accent
                font.family: Config.font
                font.pixelSize: 34
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "All caught up"
                color: Config.textDim
                font.family: Config.font
                font.pixelSize: Config.fontSize
            }
        }

        // ── Groups ──
        Flickable {
            id: flick
            x: 12
            y: header.y + header.height + 14
            width: parent.width - 24
            height: parent.height - y - 12
            contentHeight: groupsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: groupsCol
                width: flick.width
                spacing: 14

                Repeater {
                    model: win.groups
                    delegate: Column {
                        id: group
                        required property var modelData
                        property bool expanded: false
                        readonly property var shownItems: expanded ? modelData.items : modelData.items.slice(0, 3)
                        width: groupsCol.width
                        spacing: 6

                        // Group header: icon · app · count · "show all"
                        Item {
                            width: parent.width
                            height: 22
                            AppIcon {
                                id: gIcon
                                width: 18; height: 18
                                anchors.verticalCenter: parent.verticalCenter
                                source: Notifs.appIconFor(group.modelData.items[0])
                                name: group.modelData.app
                            }
                            Text {
                                anchors.left: gIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: group.modelData.app + "  " + group.modelData.items.length
                                color: Config.textDim
                                font.family: Config.font
                                font.pixelSize: Config.fontSize - 1
                                font.bold: true
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                visible: group.modelData.items.length > 3
                                text: group.expanded ? "show less" : "+" + (group.modelData.items.length - 3) + " more"
                                color: Config.accent
                                font.family: Config.font
                                font.pixelSize: Config.fontSize - 2
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: group.expanded = !group.expanded
                                }
                            }
                        }

                        Repeater {
                            model: group.shownItems
                            delegate: Rectangle {
                                id: card
                                required property var modelData
                                readonly property var n: modelData
                                readonly property bool urgent: n.urgency === NotificationUrgency.Critical
                                readonly property bool chat: Notifs.isChat(n)
                                readonly property var buttons: n.actions.filter(a => a.identifier !== "default" && a.text !== "")
                                width: group.width
                                height: cardCol.implicitHeight + 20
                                radius: 10
                                color: cardMouse.containsMouse ? Qt.lighter(Config.panelBg, 1.6) : Qt.lighter(Config.panelBg, 1.35)
                                border.color: urgent ? Config.accentAlt : Config.pillBorder
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }

                                MouseArea {
                                    id: cardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.activate(card.n, win.screen)
                                }

                                ClippingRectangle {   // sender picture, if the app sent one
                                    id: pic
                                    visible: card.n.image !== ""
                                    x: 10; y: 10
                                    width: visible ? 36 : 0; height: 36; radius: 18
                                    color: Config.pillBg
                                    Image {
                                        anchors.fill: parent
                                        source: card.n.image
                                        sourceSize: Qt.size(72, 72)
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }

                                Column {
                                    id: cardCol
                                    x: pic.visible ? pic.x + pic.width + 10 : 12
                                    y: 10
                                    width: card.width - x - 34
                                    spacing: 4
                                    Text {
                                        width: parent.width
                                        text: card.n.summary
                                        color: Config.text
                                        font.family: Config.font
                                        font.pixelSize: Config.fontSize
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        visible: text !== ""
                                        text: card.n.body
                                        textFormat: Text.StyledText
                                        color: Config.text
                                        opacity: 0.85
                                        font.family: Config.font
                                        font.pixelSize: Config.fontSize - 1
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        spacing: 8
                                        Text {
                                            text: Notifs.ago(card.n) + (card.chat ? "  ·  click to reply" : "")
                                            color: Config.textDim
                                            font.family: Config.font
                                            font.pixelSize: Config.fontSize - 3
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                    Flow {   // the app's own buttons
                                        width: parent.width
                                        visible: card.buttons.length > 0
                                        spacing: 6
                                        Repeater {
                                            model: card.buttons
                                            delegate: Pill {
                                                id: act
                                                required property var modelData
                                                padding: 2
                                                IconButton {
                                                    glyph: ""
                                                    label: act.modelData.text
                                                    onClicked: act.modelData.invoke()
                                                }
                                            }
                                        }
                                    }
                                }

                                IconButton {   // dismiss
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 6
                                    glyph: Config.iClose
                                    size: 12
                                    color: Config.textDim
                                    opacity: cardMouse.containsMouse || hovered ? 1 : 0.4
                                    onClicked: Notifs.dismiss(card.n)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
