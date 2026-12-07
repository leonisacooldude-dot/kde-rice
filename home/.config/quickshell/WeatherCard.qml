// Weather card: slides down out of the middle of the bar.
// "hey Odysseus, weather" / `qs ipc call weather open`. Esc or a click outside closes it; opened by
// voice it also goes away after Config.weatherAutoHideSeconds (not while the mouse is on it).
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

PanelWindow {
    id: win
    screen: Weather.screen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "qsbar-weather"

    readonly property var d: Weather.data
    readonly property string tu: d ? "°" : ""

    function hourLabel(iso) {   // "2026-12-05T15:00" -> "15:00" or "3pm"
        const h = parseInt(iso.slice(11, 13));
        if (Time.use24h) return iso.slice(11, 16);
        return (h % 12 || 12) + (h < 12 ? "am" : "pm");
    }
    function dayLabel(iso, i) {
        if (i === 0) return "Today";
        const [y, m, dd] = iso.split("-").map(Number);
        return Qt.formatDate(new Date(y, m - 1, dd), "ddd");
    }

    MouseArea { anchors.fill: parent; onClicked: Weather.hide() }   // click outside closes
    Item { anchors.fill: parent; focus: true; Keys.onEscapePressed: Weather.hide() }

    // The card lives in a clipped strip just under the bar, so it appears to come out of the bar.
    Item {
        id: slot
        x: Math.round((win.width - card.width) / 2)
        y: Config.screenMargin + Config.barHeight + Config.gap / 2
        width: card.width + 80           // room for the shadow
        height: card.height + 80
        transform: Translate { x: -40 }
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
            y: -height                   // starts tucked up inside the bar
            width: 470
            height: body.implicitHeight + 34
            radius: 16
            color: Config.panelBg
            border.color: Config.pillBorder
            border.width: 1
            opacity: 0

            HoverHandler { id: hover }
            MouseArea { anchors.fill: parent; onClicked: {} }   // clicks on the card don't close it

            ParallelAnimation {
                id: dropIn
                running: true
                NumberAnimation { target: card; property: "y"; to: Config.gap / 2; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                NumberAnimation { target: card; property: "opacity"; to: 1; duration: 200 }
            }
            ParallelAnimation {
                id: liftOut
                NumberAnimation { target: card; property: "y"; to: -card.height; duration: 240; easing.type: Easing.InCubic }
                NumberAnimation { target: card; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InQuad }
                onFinished: { Weather.open = false; Weather.closing = false; }
            }
            Connections {
                target: Weather
                function onClosingChanged() { if (Weather.closing) { dropIn.stop(); liftOut.start(); } }
            }

            Timer {
                interval: Config.weatherAutoHideSeconds * 1000
                running: Weather.autoHide && !hover.hovered && !Weather.closing
                onTriggered: Weather.hide()
            }

            Column {
                id: body
                x: 20; y: 17
                width: card.width - 40
                spacing: 14

                // ── Now ──
                Item {
                    width: parent.width
                    height: 72
                    Text {
                        id: bigIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.d ? Weather.glyph(win.d.now.icon, win.d.now.day) : Weather.glyph("cloudy")
                        color: Config.accent
                        font.family: Config.font
                        font.pixelSize: 60
                    }
                    Column {
                        anchors.left: bigIcon.right
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: win.d ? win.d.now.temp + "°" : (Weather.error ? "—" : "…")
                            color: Config.text
                            font.family: Config.font
                            font.pixelSize: 38
                            font.bold: true
                        }
                        Text {
                            text: win.d ? win.d.now.text : (Weather.error || "Loading…")
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize + 1
                        }
                    }
                    Column {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        visible: !!win.d
                        Text {
                            anchors.right: parent.right
                            text: win.d ? win.d.place : ""
                            color: Config.accent
                            font.family: Config.font
                            font.pixelSize: Config.fontSize + 1
                            font.bold: true
                        }
                        Text {
                            anchors.right: parent.right
                            text: win.d ? `feels ${win.d.now.feels}° · H ${win.d.days[0].hi}° L ${win.d.days[0].lo}°` : ""
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize
                        }
                        Text {
                            anchors.right: parent.right
                            text: win.d ? `${String.fromCodePoint(0xF059D)} ${win.d.now.wind} ${win.d.units.wind}  ${String.fromCodePoint(0xF058E)} ${win.d.now.humidity}%` : ""
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Config.pillBorder; visible: !!win.d }

                // ── Next 24 hours, every 3 ──
                Row {
                    visible: !!win.d
                    width: parent.width
                    Repeater {
                        model: win.d ? win.d.hours : []
                        Column {
                            width: body.width / Math.max(win.d.hours.length, 1)
                            spacing: 3
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.hourLabel(modelData.time); color: Config.textDim; font.family: Config.font; font.pixelSize: Config.fontSize - 1 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.glyph(modelData.icon, modelData.day); color: Config.text; font.family: Config.font; font.pixelSize: 22 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.temp + "°"; color: Config.text; font.family: Config.font; font.pixelSize: Config.fontSize; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.rain >= 10 ? modelData.rain + "%" : " "; color: Config.accent; font.family: Config.font; font.pixelSize: Config.fontSize - 2 }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Config.pillBorder; visible: !!win.d }

                // ── Days ──
                Column {
                    visible: !!win.d
                    width: parent.width
                    spacing: 5
                    Repeater {
                        model: win.d ? win.d.days : []
                        Item {
                            width: body.width
                            height: 22
                            Text { id: dn; width: 62; anchors.verticalCenter: parent.verticalCenter; text: win.dayLabel(modelData.date, index); color: index === 0 ? Config.accent : Config.text; font.family: Config.font; font.pixelSize: Config.fontSize; font.bold: index === 0 }
                            Text { id: di; x: 66; width: 26; anchors.verticalCenter: parent.verticalCenter; text: Weather.glyph(modelData.icon, true); color: Config.text; font.family: Config.font; font.pixelSize: 17 }
                            Text { x: 98; width: 150; anchors.verticalCenter: parent.verticalCenter; text: modelData.text; color: Config.textDim; elide: Text.ElideRight; font.family: Config.font; font.pixelSize: Config.fontSize - 1 }
                            Text { x: 252; width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: modelData.rain >= 10 ? modelData.rain + "%" : ""; color: Config.accent; font.family: Config.font; font.pixelSize: Config.fontSize - 1 }
                            // Low–high bar on the week's range.
                            Item {
                                id: range
                                x: 300; width: body.width - 300; height: parent.height
                                readonly property int wlo: Math.min(...win.d.days.map(x => x.lo))
                                readonly property int whi: Math.max(...win.d.days.map(x => x.hi))
                                readonly property real span: Math.max(whi - wlo, 1)
                                Text { id: lo; anchors.verticalCenter: parent.verticalCenter; width: 32; horizontalAlignment: Text.AlignRight; text: modelData.lo + "°"; color: Config.textDim; font.family: Config.font; font.pixelSize: Config.fontSize }
                                Rectangle {
                                    id: track
                                    x: 40; width: parent.width - 80; height: 4; radius: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.alpha(Config.text, 0.12)
                                    Rectangle {
                                        x: track.width * (modelData.lo - range.wlo) / range.span
                                        width: Math.max(track.width * (modelData.hi - modelData.lo) / range.span, 4)
                                        height: parent.height; radius: 2
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0; color: Config.accentAlt }
                                            GradientStop { position: 1; color: Config.accent }
                                        }
                                    }
                                }
                                Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: modelData.hi + "°"; color: Config.text; font.family: Config.font; font.pixelSize: Config.fontSize; font.bold: true }
                            }
                        }
                    }
                }

                Text {
                    visible: !!win.d
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: win.d ? `${String.fromCodePoint(0xF059C)} ${win.d.sunrise}   ${String.fromCodePoint(0xF059B)} ${win.d.sunset}` +
                                  (Weather.error ? "   · offline, showing the last forecast" : "") : ""
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 1
                }
            }
        }
    }
}
