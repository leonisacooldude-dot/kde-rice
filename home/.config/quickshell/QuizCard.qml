// Quiz card: slides down out of the middle of the bar (right click the study timer, or "hey Odysseus, quiz me").
//   Read the question · write what you remember · Ctrl+Enter: the local model marks it against your note
//   · then 1–5: how well you knew it (saves confidence + reviewed, logs it, next question).
// Esc or a click outside closes it.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

PanelWindow {
    id: win
    screen: Quiz.screen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "qsbar-quiz"

    readonly property var c: Quiz.card
    readonly property string stage: Quiz.stage
    readonly property color good: "#8fd18a"
    readonly property color meh: "#e6b84f"
    readonly property color bad: Config.accentAlt
    function verdictColour(v) { return v === "right" ? good : v === "partly" ? meh : bad; }

    MouseArea { anchors.fill: parent; onClicked: Quiz.hide() }

    // Keys that work when you're not typing: 1–5 rate, Enter next/check, Esc close.
    Item {
        id: keys
        anchors.fill: parent
        focus: win.stage !== "ask"
        Keys.onEscapePressed: Quiz.hide()
        Keys.onPressed: e => {
            if (win.stage === "marked" && e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { Quiz.rate(e.key - Qt.Key_0); e.accepted = true; }
        }
    }
    onStageChanged: if (stage === "ask") { answer.text = ""; answer.forceActiveFocus(); } else keys.forceActiveFocus()

    component Button: Rectangle {
        property string text
        property bool primary: false
        property color tint: Config.accent
        signal clicked()
        width: label.implicitWidth + 26; height: 30; radius: 8
        color: primary ? tint : mouse.containsMouse ? Config.hover : Qt.alpha(Config.text, 0.07)
        Text {
            id: label
            anchors.centerIn: parent
            text: parent.text
            color: parent.primary ? Config.accentText : Config.text
            font.family: Config.font
            font.pixelSize: Config.fontSize
            font.bold: parent.primary
        }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    Item {
        id: slot
        x: Math.round((win.width - card.width) / 2) - 40
        y: Config.screenMargin + Config.barHeight + Config.gap / 2
        width: card.width + 80
        height: card.height + 80
        clip: true

        RectangularShadow {
            anchors.fill: card
            radius: card.radius
            blur: 40
            color: "#000000"
            opacity: 0.45 * card.opacity
        }

        Rectangle {
            id: card
            x: 40
            y: -1000                     // the drop-in animation starts it just above (not a binding: the card grows)
            width: 600
            height: body.implicitHeight + 36
            radius: 16
            color: Config.panelBg
            border.color: Config.pillBorder
            border.width: 1
            opacity: 0
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea { anchors.fill: parent; onClicked: {} }

            ParallelAnimation {
                running: true
                NumberAnimation { target: card; property: "y"; from: -card.height; to: Config.gap / 2; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                NumberAnimation { target: card; property: "opacity"; to: 1; duration: 200 }
            }
            ParallelAnimation {
                id: liftOut
                NumberAnimation { target: card; property: "y"; to: -card.height; duration: 240; easing.type: Easing.InCubic }
                NumberAnimation { target: card; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InQuad }
                onFinished: { Quiz.open = false; Quiz.closing = false; }
            }
            Connections {
                target: Quiz
                function onClosingChanged() { if (Quiz.closing) liftOut.start(); }
            }

            Column {
                id: body
                x: 22; y: 18
                width: card.width - 44
                spacing: 14

                // ── Header ──
                Item {
                    width: parent.width
                    height: 22
                    Text {
                        id: head
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.iQuiz + "  Quiz" + (win.c ? "   " : "")
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: Config.fontSize + 2
                        font.bold: true
                    }
                    Text {
                        anchors.left: head.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.c ? (win.c.kind + (win.c.topic ? " · " + win.c.topic : "")) : ""
                        color: Config.accent
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: !win.c ? "" : (win.c.isDue ? win.c.left + " due" : "extra practice") + (Quiz.count ? " · " + Quiz.count + " done" : "")
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                }

                // ── Nothing to ask / loading / errors ──
                Text {
                    visible: win.stage === "loading" || win.stage === "none" || win.stage === "error"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: win.stage === "loading" ? "Finding a question…"
                        : win.stage === "error" ? Quiz.error
                        : Quiz.count ? `That's everything for now: ${Quiz.count} done.`
                        : "Nothing to quiz yet. Write a Concept or Study note with a Question and My answer, and it'll show up here."
                    color: win.stage === "error" ? win.bad : Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize + 1
                }

                // ── The question ──
                Text {
                    visible: !!win.c && win.stage !== "loading" && win.stage !== "none" && win.stage !== "error"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: win.c ? win.c.question : ""
                    color: Config.text
                    font.family: Config.font
                    font.pixelSize: Config.fontSize + 5
                    font.bold: true
                    lineHeight: 1.1
                }

                // ── Your answer ──
                Rectangle {
                    visible: win.stage === "ask" || win.stage === "marking" || win.stage === "marked"
                    width: parent.width
                    height: Math.max(96, answer.contentHeight + 22)
                    radius: 10
                    color: Qt.alpha(Config.text, 0.06)
                    border.color: answer.activeFocus ? Config.accent : Config.pillBorder
                    TextEdit {
                        id: answer
                        anchors.fill: parent
                        anchors.margins: 11
                        wrapMode: TextEdit.Wrap
                        readOnly: win.stage !== "ask"
                        color: Config.text
                        selectionColor: Qt.alpha(Config.accent, 0.4)
                        font.family: Config.font
                        font.pixelSize: Config.fontSize + 1
                        Keys.onPressed: e => {
                            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { Quiz.mark(answer.text); e.accepted = true; }
                            else if (e.key === Qt.Key_Escape) { Quiz.hide(); e.accepted = true; }
                        }
                    }
                    Text {
                        visible: !answer.text && win.stage === "ask"
                        x: 11; y: 11
                        text: "What do you remember? (Ctrl+Enter to check)"
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize + 1
                    }
                }

                Row {
                    visible: win.stage === "ask"
                    spacing: 8
                    Button { text: Quiz.ai ? "Check it" : "Show my note"; primary: true; onClicked: Quiz.mark(answer.text) }
                    Button { text: "Show my note"; visible: Quiz.ai; onClicked: Quiz.reveal() }
                    Button { text: "Skip"; onClicked: Quiz.skip() }
                }
                Text {
                    visible: win.stage === "marking"
                    text: "Marking it…"
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize
                }

                // ── Marked ──
                Column {
                    visible: win.stage === "marked"
                    width: parent.width
                    spacing: 10
                    Row {
                        visible: !!Quiz.result
                        spacing: 10
                        width: parent.width
                        Rectangle {
                            id: verdict
                            width: vText.implicitWidth + 18; height: 24; radius: 12
                            color: Qt.alpha(win.verdictColour(Quiz.result?.verdict), 0.2)
                            border.color: win.verdictColour(Quiz.result?.verdict)
                            Text {
                                id: vText
                                anchors.centerIn: parent
                                text: ({ right: "Got it", partly: "Partly", wrong: "Not yet" })[Quiz.result?.verdict] ?? ""
                                color: win.verdictColour(Quiz.result?.verdict)
                                font.family: Config.font
                                font.pixelSize: Config.fontSize
                                font.bold: true
                            }
                        }
                        Text {
                            width: parent.width - verdict.width - 10
                            wrapMode: Text.WordWrap
                            text: Quiz.result?.feedback ?? ""
                            color: Config.text
                            font.family: Config.font
                            font.pixelSize: Config.fontSize
                        }
                    }
                    Text {
                        visible: !Quiz.result && Quiz.error !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Quiz.error
                        color: win.meh
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                    Text {
                        text: "Your note"
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                    Rectangle {
                        width: parent.width
                        height: noteText.implicitHeight + 20
                        radius: 10
                        color: Qt.alpha(Config.accent, 0.08)
                        border.color: Qt.alpha(Config.accent, 0.3)
                        Text {
                            id: noteText
                            x: 11; y: 10
                            width: parent.width - 22
                            wrapMode: Text.WordWrap
                            text: win.c ? win.c.answer : ""
                            color: Config.text
                            font.family: Config.font
                            font.pixelSize: Config.fontSize
                        }
                    }
                    Text {
                        text: "How well did you know it?  (keys 1–5)"
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                    Row {
                        spacing: 6
                        Repeater {
                            model: [[1, "No idea"], [2, "Shaky"], [3, "Mostly"], [4, "Solid"], [5, "Could teach it"]]
                            Button {
                                text: modelData[0] + " " + modelData[1]
                                primary: Quiz.result?.confidence === modelData[0]
                                onClicked: Quiz.rate(modelData[0])
                            }
                        }
                    }
                }

                Row {
                    visible: win.stage === "none" || win.stage === "error"
                    spacing: 8
                    Button { text: "Close"; onClicked: Quiz.hide() }
                    Button { text: "Try again"; visible: win.stage === "error"; onClicked: Quiz.next() }
                }
            }
        }
    }
}
