// Calendar: drops down under the clock when you click it.
// ‹ › or the scroll wheel change month · click the month name to jump back to today.
// Esc / click outside closes.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

PanelWindow {
    id: win
    screen: Time.calendarScreen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "qsbar-calendar"

    readonly property date today: Time.date
    property int year: today.getFullYear()
    property int month: today.getMonth()        // 0-11
    readonly property bool onThisMonth: year === today.getFullYear() && month === today.getMonth()

    function shift(by) {
        const d = new Date(year, month + by, 1);
        year = d.getFullYear();
        month = d.getMonth();
    }
    function goToday() { year = today.getFullYear(); month = today.getMonth(); }

    // 6 weeks x 7 days, Monday first.
    readonly property var days: {
        const first = new Date(year, month, 1);
        const offset = (first.getDay() + 6) % 7;
        const out = [];
        for (let i = 0; i < 42; i++) out.push(new Date(year, month, 1 - offset + i));
        return out;
    }
    function isToday(d) {
        return d.getDate() === today.getDate() && d.getMonth() === today.getMonth()
            && d.getFullYear() === today.getFullYear();
    }
    // ISO week number for the row starting on Monday d.
    function weekNo(d) {
        const t = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3);   // that week's Thursday
        const jan4 = new Date(t.getFullYear(), 0, 4);
        return 1 + Math.round(((t - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    MouseArea { anchors.fill: parent; onClicked: Time.calendarOpen = false }   // click outside closes
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Time.calendarOpen = false
        Keys.onLeftPressed: win.shift(-1)
        Keys.onRightPressed: win.shift(1)
    }

    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        blur: 40
        color: "#000000"
        opacity: 0.45 * card.opacity
    }

    Rectangle {
        id: card
        readonly property int cell: 34
        x: Math.max(Config.screenMargin, Math.min(Time.calendarX, win.width - width - Config.screenMargin))
        y: Config.screenMargin + Config.barHeight + Config.gap
        width: grid.width + 36
        height: col.implicitHeight + 32
        radius: 14
        color: Config.panelBg
        border.color: Config.pillBorder
        border.width: 1

        MouseArea {   // swallow clicks; wheel changes month
            anchors.fill: parent
            onWheel: w => win.shift(w.angleDelta.y > 0 ? -1 : 1)
        }

        // Drop down from the bar.
        transform: Translate { id: drop; y: -14 }
        opacity: 0
        Component.onCompleted: { dropIn.start(); fadeIn.start(); }
        NumberAnimation { id: dropIn; target: drop; property: "y"; to: 0; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { id: fadeIn; target: card; property: "opacity"; to: 1; duration: 150 }

        Column {
            id: col
            x: 18; y: 16
            spacing: 12

            // Today, big.
            Column {
                spacing: 0
                Text {
                    text: Qt.formatDateTime(win.today, Time.timeFormat)
                    color: Config.text
                    font.family: Config.font
                    font.pixelSize: 30
                    font.bold: true
                }
                Text {
                    text: Qt.formatDate(win.today, "dddd d MMMM yyyy")
                    color: Config.accent
                    font.family: Config.font
                    font.pixelSize: Config.fontSize
                }
            }

            Rectangle { width: grid.width; height: 1; color: Config.pillBorder }

            // Month · ‹ ›
            Item {
                width: grid.width
                height: 26
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 4
                    text: Qt.formatDate(new Date(win.year, win.month, 1),
                                        win.year === win.today.getFullYear() ? "MMMM" : "MMMM yyyy")
                    color: monthMouse.containsMouse && !win.onThisMonth ? Config.accent : Config.text
                    font.family: Config.font
                    font.pixelSize: Config.fontSize + 1
                    font.bold: true
                    MouseArea {
                        id: monthMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: win.onThisMonth ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: win.goToday()
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    IconButton { glyph: Config.g(0xF0141); size: 16; onClicked: win.shift(-1) }   // chevron-left
                    IconButton { glyph: Config.g(0xF0142); size: 16; onClicked: win.shift(1) }    // chevron-right
                }
            }

            // Week numbers + day grid
            Grid {
                id: grid
                columns: 8
                columnSpacing: 2
                rowSpacing: 2

                // Header row: "wk" + Mon..Sun
                Repeater {
                    model: ["", "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    delegate: Text {
                        required property string modelData
                        required property int index
                        width: index === 0 ? 24 : card.cell
                        height: 22
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: index >= 6 ? Qt.alpha(Config.accent, 0.8) : Config.textDim
                        font.family: Config.font
                        font.pixelSize: Config.fontSize - 2
                        font.bold: true
                    }
                }

                Repeater {
                    model: 48   // 6 rows x (week number + 7 days)
                    delegate: Item {
                        id: cellItem
                        required property int index
                        readonly property bool isWeek: index % 8 === 0
                        readonly property var d: win.days[Math.floor(index / 8) * 7 + (isWeek ? 0 : index % 8 - 1)]
                        readonly property bool inMonth: d.getMonth() === win.month
                        readonly property bool today: !isWeek && win.isToday(d)
                        readonly property bool weekend: !isWeek && index % 8 >= 6
                        width: isWeek ? 24 : card.cell
                        height: card.cell

                        Rectangle {
                            visible: !cellItem.isWeek
                            anchors.centerIn: parent
                            width: card.cell - 4; height: width
                            radius: width / 2
                            color: cellItem.today ? Config.accent
                                 : dayMouse.containsMouse ? Config.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: 100 } }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: cellItem.isWeek ? win.weekNo(cellItem.d) : cellItem.d.getDate()
                            color: cellItem.today ? Config.accentText
                                 : cellItem.isWeek ? Qt.alpha(Config.textDim, 0.6)
                                 : !cellItem.inMonth ? Qt.alpha(Config.textDim, 0.45)
                                 : cellItem.weekend ? Config.accent
                                 : Config.text
                            font.family: Config.font
                            font.pixelSize: cellItem.isWeek ? Config.fontSize - 3 : Config.fontSize
                            font.bold: cellItem.today
                        }
                        MouseArea {   // days from the next/previous month jump there
                            id: dayMouse
                            anchors.fill: parent
                            enabled: !cellItem.isWeek
                            hoverEnabled: true
                            onClicked: if (!cellItem.inMonth) win.shift(cellItem.d < new Date(win.year, win.month, 1) ? -1 : 1)
                        }
                    }
                }
            }
        }
    }
}
