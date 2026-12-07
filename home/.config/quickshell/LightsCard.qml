// Lights card: slides down under the bulb pill (right click it).
//   colour wheel · brightness · warm-to-cool white · scenes · each bulb (switch, blink, rename)
// Click a bulb's name to have the wheel change only that one (click more to add them; "All" goes back).
// Esc or a click outside closes it.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.services

PanelWindow {
    id: win
    screen: Lights.screen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "qsbar-lights"

    // What the controls show: the first bulb they change that's on (else the first one they change).
    readonly property var shown: Lights.targetBulbs.find(b => b.on) ?? Lights.targetBulbs[0] ?? null
    readonly property string targetText: Lights.targets.length === 0 ? "all bulbs"
        : Lights.targetBulbs.map(b => b.name).join(", ")

    // Scene names from lights.toml, in file order.
    property var scenes: []
    FileView {
        path: Quickshell.env("HOME") + "/hey-odysseus/lights.toml"
        printErrors: false
        onLoaded: {
            const t = text(), s = t.indexOf("[scenes]");
            if (s < 0) return;
            const names = [];
            for (const line of t.slice(s + 8).split("\n")) {
                if (/^\s*\[/.test(line)) break;
                const m = /^\s*([A-Za-z_-]+)\s*=/.exec(line);
                if (m && m[1] !== "cozy") names.push(m[1]);   // cozy = cosy
            }
            win.scenes = names;
        }
    }

    MouseArea { anchors.fill: parent; onClicked: Lights.hide() }   // click outside closes
    Item { id: keys; anchors.fill: parent; focus: true; Keys.onEscapePressed: Lights.hide() }

    // ── Little building blocks ──
    component Toggle: Rectangle {
        property bool on: false
        signal toggled()
        width: 34; height: 18; radius: 9
        color: on ? Config.accent : Qt.alpha(Config.text, 0.15)
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            width: 14; height: 14; radius: 7; y: 2
            x: parent.on ? parent.width - width - 2 : 2
            color: parent.on ? Config.accentText : Config.text
            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.toggled() }
    }
    component Track: Item {   // a slider: value 0-1, moved(v) while dragging, done(v) on release
        id: tr
        property real value: 0
        property alias fill: bar.gradient
        property color knob: Config.text
        signal moved(real v)
        signal done(real v)
        height: 22
        Rectangle {
            id: bar
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 8; radius: 4
        }
        Rectangle {
            width: 16; height: 16; radius: 8
            anchors.verticalCenter: parent.verticalCenter
            x: tr.value * (tr.width - width)
            color: tr.knob
            border.color: Config.panelBg; border.width: 2
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function v(mx) { return Math.max(0, Math.min(1, (mx - 8) / (tr.width - 16))); }
            onPressed: m => { tr.value = v(m.x); tr.moved(tr.value); }
            onPositionChanged: m => { if (pressed) { tr.value = v(m.x); tr.moved(tr.value); } }
            onReleased: m => tr.done(v(m.x))
            onWheel: w => { tr.value = Math.max(0, Math.min(1, tr.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))); tr.done(tr.value); }
        }
    }
    component Chip: Rectangle {
        property string text
        property bool active: false
        signal clicked()
        width: chipText.implicitWidth + 18; height: 24; radius: 12
        color: active ? Qt.alpha(Config.accent, 0.25) : chipMouse.containsMouse ? Config.hover : Qt.alpha(Config.text, 0.06)
        border.color: active ? Config.accent : "transparent"
        Text {
            id: chipText
            anchors.centerIn: parent
            text: parent.text
            color: Config.text
            font.family: Config.font
            font.pixelSize: Config.fontSize - 1
        }
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    // Sends while dragging, at most every 120 ms (the newest value wins).
    property var pendingSet: null
    function push(fields) { pendingSet = fields; if (!throttle.running) { Lights.set(fields); pendingSet = null; throttle.start(); } }
    Timer { id: throttle; interval: 120; onTriggered: if (win.pendingSet) { Lights.set(win.pendingSet); win.pendingSet = null; start(); } }

    // The card lives in a clipped strip just under the bar, so it comes out of the bar.
    Item {
        id: slot
        x: Math.round(Math.max(Config.screenMargin, Math.min(Lights.rightX - card.width, win.width - card.width - Config.screenMargin))) - 40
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
            width: 380
            height: body.implicitHeight + 32
            radius: 16
            color: Config.panelBg
            border.color: Config.pillBorder
            border.width: 1
            opacity: 0

            MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }   // clicks on the card don't close it

            ParallelAnimation {
                running: true
                NumberAnimation { target: card; property: "y"; from: -card.height; to: Config.gap / 2; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                NumberAnimation { target: card; property: "opacity"; to: 1; duration: 200 }
            }
            ParallelAnimation {
                id: liftOut
                NumberAnimation { target: card; property: "y"; to: -card.height; duration: 240; easing.type: Easing.InCubic }
                NumberAnimation { target: card; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InQuad }
                onFinished: Lights.closed()
            }
            Connections {
                target: Lights
                function onClosingChanged() { if (Lights.closing) liftOut.start(); }
            }

            Column {
                id: body
                x: 18; y: 16
                width: card.width - 36
                spacing: 14

                // ── Header ──
                Item {
                    width: parent.width
                    height: 24
                    Text {
                        id: title
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.iBulb + "  Lights"
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: Config.fontSize + 2
                        font.bold: true
                    }
                    Text {
                        anchors.left: title.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lights.error ? Lights.error : Lights.live ? "" : "connecting…"
                        color: Lights.error ? Config.accentAlt : Config.textDim
                        elide: Text.ElideRight
                        width: parent.width - title.width - allSwitch.width - 30
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                    }
                    Toggle {
                        id: allSwitch
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        on: Lights.anyOn
                        onToggled: Lights.toggleAll()
                    }
                }

                // ── Colour wheel ──
                Item {
                    width: parent.width
                    height: 190
                    opacity: Lights.live ? 1 : 0.4

                    Canvas {
                        id: wheel
                        width: 190; height: 190
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property real r: width / 2
                        // Hue goes round clockwise from 3 o'clock; white in the middle, full colour at the edge.
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            for (let a = 0; a < 360; a += 0.5) {
                                ctx.fillStyle = Qt.hsva(a / 360, 1, 1, 1);
                                ctx.beginPath();
                                ctx.moveTo(r, r);
                                ctx.arc(r, r, r, (a - 0.4) * Math.PI / 180, (a + 0.9) * Math.PI / 180);
                                ctx.closePath();
                                ctx.fill();
                            }
                            const g = ctx.createRadialGradient(r, r, 0, r, r, r);
                            g.addColorStop(0, "#ffffffff");
                            g.addColorStop(1, "#00ffffff");
                            ctx.fillStyle = g;
                            ctx.beginPath();
                            ctx.arc(r, r, r, 0, 2 * Math.PI);
                            ctx.fill();
                        }
                        // Where the shown bulb is on the wheel (whites sit in the middle).
                        readonly property real mh: win.shown && !win.shown.temp ? win.shown.hue : 0
                        readonly property real ms: win.shown && !win.shown.temp ? win.shown.sat / 100 : 0
                        Rectangle {
                            width: 20; height: 20; radius: 10
                            x: wheel.r + Math.cos(wheel.mh * Math.PI / 180) * wheel.ms * (wheel.r - 4) - 10
                            y: wheel.r + Math.sin(wheel.mh * Math.PI / 180) * wheel.ms * (wheel.r - 4) - 10
                            color: win.shown ? Lights.bulbColour(win.shown) : "white"
                            border.color: "#ffffff"; border.width: 3
                            layer.enabled: true
                            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowOpacity: 0.6 }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.CrossCursor
                            enabled: Lights.live
                            function at(m) {
                                const dx = m.x - wheel.r, dy = m.y - wheel.r;
                                const hue = Math.round((Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360);
                                const sat = Math.round(Math.min(1, Math.hypot(dx, dy) / (wheel.r - 4)) * 100);
                                win.push({ on: true, hue: hue, sat: sat });
                            }
                            onPressed: m => at(m)
                            onPositionChanged: m => { if (pressed) at(m); }
                        }
                    }
                }

                // ── Brightness ──
                Row {
                    spacing: 10
                    opacity: Lights.live ? 1 : 0.4
                    Text { width: 22; anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(0xF00DE); color: Config.textDim; font.family: Config.font; font.pixelSize: 16 }   // brightness-6
                    Track {
                        id: brightTrack
                        width: body.width - 76
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: Lights.live
                        value: win.shown ? (win.shown.bright - 1) / 99 : 0
                        knob: win.shown ? Lights.bulbColour(win.shown) : Config.text
                        fill: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.alpha(Config.text, 0.1) }
                            GradientStop { position: 1; color: win.shown ? Lights.bulbColour(win.shown) : Config.text }
                        }
                        onMoved: v => win.push({ on: true, bright: Math.round(1 + v * 99) })
                        onDone: v => win.push({ on: true, bright: Math.round(1 + v * 99) })
                    }
                    Text {
                        width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                        text: win.shown ? win.shown.bright + "%" : ""
                        color: Config.text; font.family: Config.font; font.pixelSize: Config.fontSize
                    }
                }

                // ── White: warm to cool ──
                Row {
                    spacing: 10
                    opacity: Lights.live ? 1 : 0.4
                    Text { width: 22; anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(0xF050F); color: Config.textDim; font.family: Config.font; font.pixelSize: 16 }   // thermometer
                    Track {
                        width: body.width - 76
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: Lights.live
                        value: win.shown && win.shown.temp ? (win.shown.temp - 2500) / 4000 : 0.4
                        knob: win.shown && win.shown.temp ? Lights.kelvin(win.shown.temp) : Qt.alpha(Config.text, 0.5)
                        fill: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Lights.kelvin(2500) }
                            GradientStop { position: 1; color: Lights.kelvin(6500) }
                        }
                        onMoved: v => win.push({ on: true, temp: Math.round(2500 + v * 4000) })
                        onDone: v => win.push({ on: true, temp: Math.round(2500 + v * 4000) })
                    }
                    Text {
                        width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                        text: win.shown && win.shown.temp ? Math.round(win.shown.temp / 100) / 10 + "k" : "white"
                        color: win.shown && win.shown.temp ? Config.text : Config.textDim
                        font.family: Config.font; font.pixelSize: Config.fontSize
                    }
                }

                // ── Scenes + album colours ──
                Flow {
                    width: parent.width
                    spacing: 6
                    Chip {
                        text: Config.iAlbum + " album colours"
                        active: Lights.follow
                        onClicked: Lights.setFollow(!Lights.follow)
                    }
                    Repeater {
                        model: win.scenes
                        Chip { text: modelData; onClicked: Lights.scene(modelData) }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Config.pillBorder }

                // ── Each bulb ──
                Item {
                    width: parent.width
                    height: 16
                    Text {
                        text: "The wheel changes: " + win.targetText
                        width: parent.width - allChip.width - 8
                        elide: Text.ElideRight
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        id: allChip
                        visible: Lights.targets.length > 0
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "All"
                        color: Config.accent
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 1
                        font.bold: true
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Lights.targets = [] }
                    }
                }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: Lights.bulbs
                        Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool picked: Lights.targets.includes(modelData.mac)
                            property bool editing: false
                            width: body.width
                            height: 32
                            radius: 8
                            color: picked ? Qt.alpha(Config.accent, 0.16) : rowMouse.containsMouse ? Config.hover : "transparent"
                            opacity: Lights.live ? 1 : 0.5

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: Lights.live && !row.editing
                                onClicked: Lights.pick(row.modelData.mac)
                            }
                            Rectangle {   // its colour now
                                id: dot
                                x: 8; anchors.verticalCenter: parent.verticalCenter
                                width: 14; height: 14; radius: 7
                                color: row.modelData.on ? Lights.bulbColour(row.modelData) : "transparent"
                                border.color: row.modelData.on ? Qt.alpha("#000000", 0.25) : Config.textDim
                                border.width: 1
                            }
                            Text {
                                visible: !row.editing
                                x: 32; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 32 - 120
                                elide: Text.ElideRight
                                text: row.modelData.name + (row.modelData.on ? `  · ${row.modelData.bright}%` : "  · off")
                                color: row.modelData.on ? Config.text : Config.textDim
                                font.family: Config.font
                                font.pixelSize: Config.fontSize
                                font.bold: row.picked
                            }
                            Rectangle {
                                visible: row.editing
                                x: 28; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 28 - 120; height: 24; radius: 6
                                color: Qt.alpha(Config.text, 0.08)
                                border.color: Config.accent
                                TextInput {
                                    id: nameInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 6; anchors.rightMargin: 6
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Config.text
                                    font.family: Config.font
                                    font.pixelSize: Config.fontSize
                                    maximumLength: 32
                                    clip: true
                                    onAccepted: { if (text.trim()) Lights.rename(row.modelData.mac, text.trim()); row.editing = false; keys.forceActiveFocus(); }
                                    Keys.onEscapePressed: { row.editing = false; keys.forceActiveFocus(); }
                                    onActiveFocusChanged: if (!activeFocus && row.editing) row.editing = false
                                }
                            }
                            Row {
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Repeater {
                                    model: [
                                        { g: Config.iFlash, tip: "blink", act: () => Lights.blink(row.modelData.mac) },
                                        { g: Config.iPencil, tip: "rename", act: () => { nameInput.text = row.modelData.name; row.editing = true; nameInput.forceActiveFocus(); nameInput.selectAll(); } }
                                    ]
                                    Rectangle {
                                        width: 26; height: 24; radius: 6
                                        color: iconMouse.containsMouse ? Config.hover : "transparent"
                                        Text { anchors.centerIn: parent; text: modelData.g; color: Config.textDim; font.family: Config.font; font.pixelSize: 14 }
                                        MouseArea { id: iconMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: Lights.live; onClicked: modelData.act() }
                                    }
                                }
                                Toggle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    on: row.modelData.on
                                    enabled: Lights.live
                                    onToggled: Lights.setOne(row.modelData.mac, !row.modelData.on)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
