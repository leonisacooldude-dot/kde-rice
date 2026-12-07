// Wallpaper switcher for waywallen.
// Open: wallpaper button in the bar, or `qs ipc call wallpaper toggle` (bind it to a shortcut).
// Type to search · arrows to move · Enter to apply · Esc / click outside to close.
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
    screen: Wallpapers.pickerScreen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "qsbar-wallpapers"

    readonly property var shown: {
        const q = search.text.trim().toLowerCase();
        return Wallpapers.items.filter(w => q === "" || w.name.toLowerCase().includes(q) || w.type.includes(q));
    }
    readonly property int cols: 4
    readonly property int cellW: Config.wallpaperThumbWidth + 14
    readonly property int cellH: Config.wallpaperThumbHeight + 40

    function typeGlyph(t) {
        return t === "video" ? Config.g(0xF0567)     // video
             : t === "web" ? Config.g(0xF059F)       // web
             : t === "image" ? Config.g(0xF02E9)     // image
             : Config.g(0xF0328);                    // scene (layers)
    }
    function pick(w) {
        if (!w) return;
        Wallpapers.apply(w.id);
        if (Config.wallpaperCloseOnPick) Wallpapers.close();
    }

    // Dim the desktop; click outside the panel to close.
    Rectangle {
        anchors.fill: parent
        color: "#73000000"
        MouseArea { anchors.fill: parent; onClicked: Wallpapers.close() }
    }

    RectangularShadow {   // campfire bloom around the panel
        anchors.fill: panel
        radius: 16; blur: 70; spread: 4
        color: Config.accent
        opacity: 0.35
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: win.cols * win.cellW + 36
        height: Math.min(parent.height * 0.78, 70 + Math.ceil(Math.max(1, win.shown.length) / win.cols) * win.cellH + 24)
        radius: 16
        color: Config.panelBg
        border.color: Config.pillBorder
        border.width: 1
        MouseArea { anchors.fill: parent }   // swallow clicks so they don't close

        // ── Header: title, search, prev/next ──
        Row {
            id: header
            x: 18; y: 16
            width: parent.width - 36
            height: 34
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Wallpapers"
                color: Config.text
                font.family: Config.font
                font.pixelSize: 16
                font.bold: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: win.shown.length + (search.text ? " found" : "")
                color: Config.textDim
                font.family: Config.font
                font.pixelSize: Config.fontSize - 1
            }
            Item { width: header.width - x - searchBox.width - nav.width - 20; height: 1 }

            Rectangle {
                id: searchBox
                width: 240; height: 30
                anchors.verticalCenter: parent.verticalCenter
                radius: Config.pillRadius
                color: Config.pillBg
                border.color: search.activeFocus ? Config.accent : Config.pillBorder
                Text {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: Config.g(0xF0349) + "  search"
                    color: Config.textDim
                    font.family: Config.font
                    font.pixelSize: Config.fontSize
                }
                TextInput {
                    id: search
                    x: 10; width: parent.width - 20
                    anchors.verticalCenter: parent.verticalCenter
                    color: Config.text
                    font.family: Config.font
                    font.pixelSize: Config.fontSize
                    clip: true
                    focus: true
                    onTextChanged: grid.currentIndex = 0
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) { Wallpapers.close(); e.accepted = true; }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.pick(win.shown[grid.currentIndex]); e.accepted = true; }
                        else if (e.key === Qt.Key_Left && text === "") { grid.moveCurrentIndexLeft(); e.accepted = true; }
                        else if (e.key === Qt.Key_Right && text === "") { grid.moveCurrentIndexRight(); e.accepted = true; }
                        else if (e.key === Qt.Key_Up) { grid.moveCurrentIndexUp(); e.accepted = true; }
                        else if (e.key === Qt.Key_Down) { grid.moveCurrentIndexDown(); e.accepted = true; }
                    }
                }
            }

            Row {
                id: nav
                anchors.verticalCenter: parent.verticalCenter
                IconButton { glyph: Config.iPrev; onClicked: Wallpapers.previous() }
                IconButton { glyph: Config.iNext; onClicked: Wallpapers.next() }
            }
        }

        // ── Grid of previews ──
        GridView {
            id: grid
            x: 18; y: header.y + header.height + 14
            width: win.cols * win.cellW
            height: panel.height - y - 14
            cellWidth: win.cellW
            cellHeight: win.cellH
            clip: true
            model: win.shown
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: false
            // Start on the current wallpaper once the list has loaded.
            property bool placed: false
            function place() {
                if (placed || count === 0 || Wallpapers.currentId === "") return;
                const i = win.shown.findIndex(w => w.id === Wallpapers.currentId);
                if (i >= 0) { currentIndex = i; positionViewAtIndex(i, GridView.Center); }
                placed = true;
            }
            onCountChanged: place()
            Connections { target: Wallpapers; function onCurrentIdChanged() { grid.place(); } }

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool isCurrent: modelData.id === Wallpapers.currentId
                readonly property bool selected: GridView.isCurrentItem
                readonly property bool isGif: modelData.preview.toLowerCase().endsWith(".gif")
                width: win.cellW; height: win.cellH

                ClippingRectangle {
                    id: thumb
                    x: 7; y: 4
                    width: Config.wallpaperThumbWidth
                    height: Config.wallpaperThumbHeight
                    radius: 10
                    color: Config.pillBg
                    scale: hover.containsMouse ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    Text {   // placeholder while loading / if missing
                        anchors.centerIn: parent
                        text: win.typeGlyph(card.modelData.type)
                        color: Config.textDim
                        font.family: Config.font
                        font.pixelSize: 26
                    }
                    Image {
                        anchors.fill: parent
                        source: "file://" + card.modelData.preview
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: Config.wallpaperThumbWidth * 2
                        asynchronous: true
                        cache: true
                    }
                    AnimatedImage {   // animated previews play on hover
                        anchors.fill: parent
                        visible: card.isGif && hover.containsMouse
                        source: visible ? "file://" + card.modelData.preview : ""
                        fillMode: Image.PreserveAspectCrop
                        playing: visible
                    }
                    Rectangle {   // type badge
                        x: 6; y: 6
                        width: badge.implicitWidth + 10; height: 18
                        radius: 5
                        color: "#b30b120e"
                        Text {
                            id: badge
                            anchors.centerIn: parent
                            text: win.typeGlyph(card.modelData.type) + " " + card.modelData.type
                            color: Config.text
                            font.family: Config.font
                            font.pixelSize: 10
                        }
                    }
                }
                Rectangle {   // outline: amber = current wallpaper, cream = keyboard selection
                    anchors.fill: thumb
                    anchors.margins: -3
                    radius: 13
                    color: "transparent"
                    border.width: 2
                    border.color: card.isCurrent ? Config.accent : Config.text
                    visible: card.isCurrent || card.selected
                    scale: thumb.scale
                }
                Text {
                    x: 9; y: thumb.y + thumb.height + 7
                    width: Config.wallpaperThumbWidth - 4
                    text: (card.isCurrent ? "● " : "") + card.modelData.name
                    color: card.isCurrent ? Config.accent : Config.text
                    elide: Text.ElideRight
                    font.family: Config.font
                    font.pixelSize: Config.fontSize - 1
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: grid.currentIndex = card.index
                    onClicked: win.pick(card.modelData)
                }
            }
        }
    }
}
