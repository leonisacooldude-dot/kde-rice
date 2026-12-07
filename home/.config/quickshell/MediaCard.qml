// Mini player: slides down under the media pill when you click the song.
//   cover · song / artist / album · progress bar (click or drag to seek) · controls · synced lyrics
// Lyrics: click a line to jump there; scroll to look around (it follows the song again after a moment).
// Keys: Space play/pause · ←/→ 5 s back/forward · Esc closes. A click outside closes.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs
import qs.components
import qs.services

PanelWindow {
    id: win
    screen: Player.screen ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "qsbar-media"

    readonly property var p: Player.player
    readonly property real length: p && p.lengthSupported ? p.length : 0
    readonly property real pos: p && p.positionSupported ? p.position : 0
    readonly property bool canSeek: !!p && p.canSeek && p.positionSupported && length > 0
    // Album-art colour (Spotify, see services/ArtColor.qml), else the theme accent.
    readonly property bool spotify: !!p && p.dbusName.toLowerCase().includes("spotify")
    readonly property color tint: spotify && ArtColor.valid ? ArtColor.core : Config.accent

    readonly property var lines: Player.lyrics?.synced ?? []
    // Last line whose time has come (-1 before the first).
    readonly property int lineIdx: {
        const t = pos + Config.mediaLyricsLead, L = lines;
        let lo = 0, hi = L.length - 1, ans = -1;
        while (lo <= hi) {
            const mid = (lo + hi) >> 1;
            if (L[mid][0] <= t) { ans = mid; lo = mid + 1; } else hi = mid - 1;
        }
        return ans;
    }

    function seekTo(s) { if (canSeek) p.position = Math.max(0, Math.min(s, length - 0.5)); }

    MouseArea { anchors.fill: parent; onClicked: Player.hide() }   // click outside closes
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Player.hide()
        Keys.onSpacePressed: win.p?.togglePlaying()
        Keys.onLeftPressed: win.seekTo(win.pos - 5)
        Keys.onRightPressed: win.seekTo(win.pos + 5)
    }

    // The card lives in a clipped strip just under the bar, so it comes out of the bar.
    Item {
        id: slot
        x: Math.round(Math.max(Config.screenMargin, Math.min(Player.rightX - card.width, win.width - card.width - Config.screenMargin))) - 40
        y: Config.screenMargin + Config.barHeight + Config.gap / 2
        width: card.width + 80           // room for the shadow
        height: card.height + 80
        clip: true

        RectangularShadow {
            anchors.fill: card
            radius: card.radius
            blur: 40
            color: "#000000"
            opacity: 0.45 * card.opacity
        }

        ClippingRectangle {
            id: card
            x: 40
            y: -height                   // starts tucked up inside the bar
            width: Config.mediaCardWidth
            height: body.implicitHeight + 36
            radius: 16
            color: Config.panelBg
            border.color: Config.pillBorder
            border.width: 1
            opacity: 0

            MouseArea { anchors.fill: parent; onClicked: {} }   // clicks on the card don't close it

            // Blurred cover behind everything.
            Image {
                id: backdrop
                anchors.fill: parent
                source: win.p?.trackArtUrl ?? ""
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: backdrop
                visible: backdrop.status === Image.Ready
                blurEnabled: true
                blur: 1.0
                blurMax: 64
                saturation: 0.2
                opacity: Config.mediaBackdrop
            }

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
                onFinished: { Player.open = false; Player.closing = false; }
            }
            Connections {
                target: Player
                function onClosingChanged() { if (Player.closing) { dropIn.stop(); liftOut.start(); } }
            }

            Column {
                id: body
                x: 18; y: 18
                width: card.width - 36
                spacing: 14

                // ── Players (only when there's more than one) ──
                Row {
                    visible: Mpris.players.values.length > 1
                    spacing: 6
                    Repeater {
                        model: Mpris.players.values
                        Rectangle {
                            required property var modelData
                            readonly property bool current: modelData === win.p
                            width: chip.implicitWidth + 16
                            height: 22
                            radius: 11
                            color: current ? Qt.alpha(win.tint, 0.25) : chipMouse.containsMouse ? Config.hover : "transparent"
                            border.color: current ? Qt.alpha(win.tint, 0.6) : Config.pillBorder
                            border.width: 1
                            Text {
                                id: chip
                                anchors.centerIn: parent
                                text: (modelData.isPlaying ? Config.iPlay + " " : "") + modelData.identity
                                color: parent.current ? Config.text : Config.textDim
                                font.family: Config.font
                                font.pixelSize: Config.fontSize - 2
                            }
                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Player.pinned = parent.modelData
                            }
                        }
                    }
                }

                // ── Cover + song ──
                Item {
                    width: parent.width
                    height: 96

                    ClippingRectangle {
                        id: cover
                        width: 96; height: 96
                        radius: 10
                        color: Config.hover
                        Text {
                            anchors.centerIn: parent
                            text: Config.iMusic
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: 36
                        }
                        Image {
                            anchors.fill: parent
                            source: win.p?.trackArtUrl ?? ""
                            sourceSize: Qt.size(192, 192)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }

                    Column {
                        anchors.left: cover.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.verticalCenter: cover.verticalCenter
                        spacing: 3
                        Text {
                            width: parent.width
                            text: win.p?.trackTitle || win.p?.identity || "Nothing playing"
                            color: Config.text
                            font.family: Config.font
                            font.pixelSize: Config.fontSize + 4
                            font.bold: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: win.p?.trackArtist ?? ""
                            color: win.tint
                            font.family: Config.font
                            font.pixelSize: Config.fontSize + 1
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: win.p?.trackAlbum ?? ""
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize - 1
                            elide: Text.ElideRight
                        }
                    }

                    IconButton {   // bring the player's window forward
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: -6
                        anchors.rightMargin: -6
                        visible: win.p?.canRaise ?? false
                        glyph: Config.g(0xF03CC)   // open-in-new
                        color: Config.textDim
                        size: 13
                        onClicked: { win.p.raise(); Player.hide(); }
                    }
                }

                // ── Progress ──
                Column {
                    width: parent.width
                    spacing: 4
                    visible: win.length > 0

                    Item {
                        id: bar
                        width: parent.width
                        height: 14
                        readonly property real shown: seekMouse.pressed ? seekMouse.dragPos : win.pos
                        readonly property real frac: win.length > 0 ? Math.max(0, Math.min(1, shown / win.length)) : 0
                        readonly property bool active: seekMouse.containsMouse || seekMouse.pressed

                        Rectangle {
                            id: track
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: bar.active ? 6 : 4
                            radius: height / 2
                            color: Qt.alpha(Config.text, 0.15)
                            Behavior on height { NumberAnimation { duration: 120 } }
                            Rectangle {
                                width: Math.max(track.height, track.width * bar.frac)
                                height: parent.height
                                radius: parent.radius
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: Qt.darker(win.tint, 1.25) }
                                    GradientStop { position: 1; color: win.tint }
                                }
                            }
                        }
                        Rectangle {   // knob
                            width: 12; height: 12; radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            x: track.width * bar.frac - width / 2
                            color: Config.text
                            visible: win.canSeek
                            scale: bar.active ? 1 : 0
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }
                        MouseArea {
                            id: seekMouse
                            anchors.fill: parent
                            anchors.topMargin: -4; anchors.bottomMargin: -4
                            enabled: win.canSeek
                            hoverEnabled: true
                            cursorShape: win.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                            property real dragPos: 0
                            function at(x) { return Math.max(0, Math.min(1, x / width)) * win.length; }
                            onPressed: m => dragPos = at(m.x)
                            onPositionChanged: m => { if (pressed) dragPos = at(m.x); }
                            onReleased: win.seekTo(dragPos)
                            onWheel: w => win.seekTo(win.pos + (w.angleDelta.y > 0 ? 5 : -5))
                        }
                    }

                    Item {
                        width: parent.width
                        height: elapsed.implicitHeight
                        Text {
                            id: elapsed
                            text: Player.fmt(bar.shown)
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize - 2
                        }
                        Text {
                            anchors.right: parent.right
                            text: "-" + Player.fmt(win.length - bar.shown)
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize - 2
                        }
                    }
                }

                // ── Controls ──
                Item {
                    width: parent.width
                    height: 44

                    IconButton {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.p?.shuffleSupported ?? false
                        glyph: Config.g(0xF049D)   // shuffle-variant
                        color: win.p?.shuffle ? win.tint : Config.textDim
                        size: 16
                        onClicked: win.p.shuffle = !win.p.shuffle
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 14
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: Config.iPrev; size: 20
                            enabled: win.p?.canGoPrevious ?? false
                            opacity: enabled ? 1 : 0.4
                            onClicked: win.p.previous()
                        }
                        Rectangle {   // play / pause
                            width: 44; height: 44; radius: 22
                            color: playMouse.containsMouse ? Qt.lighter(win.tint, 1.12) : win.tint
                            scale: playMouse.pressed ? 0.92 : 1
                            Behavior on scale { NumberAnimation { duration: 90 } }
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.centerIn: parent
                                text: win.p?.isPlaying ? Config.iPause : Config.iPlay
                                color: "#141210"
                                font.family: Config.font
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: playMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.p?.togglePlaying()
                            }
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: Config.iNext; size: 20
                            enabled: win.p?.canGoNext ?? false
                            opacity: enabled ? 1 : 0.4
                            onClicked: win.p.next()
                        }
                    }

                    IconButton {   // repeat: off → all → one
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.p?.loopSupported ?? false
                        readonly property int st: win.p?.loopState ?? MprisLoopState.None
                        glyph: st === MprisLoopState.Track ? Config.g(0xF0458) : Config.g(0xF0456)   // repeat-once / repeat
                        color: st === MprisLoopState.None ? Config.textDim : win.tint
                        size: 16
                        onClicked: win.p.loopState = st === MprisLoopState.None ? MprisLoopState.Playlist
                                                   : st === MprisLoopState.Playlist ? MprisLoopState.Track
                                                   : MprisLoopState.None
                    }
                }

                // ── Lyrics ──
                Item {
                    id: lyricsBox
                    visible: Config.mediaLyrics && !!win.p?.trackTitle
                    width: parent.width
                    height: Config.mediaLyricsHeight

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: Qt.alpha("#000000", 0.18)
                        border.color: Config.pillBorder
                        border.width: 1
                    }

                    // Timed lines.
                    ListView {
                        id: list
                        anchors.fill: parent
                        anchors.margins: 1
                        clip: true
                        visible: win.lines.length > 0
                        model: win.lines
                        spacing: 6
                        topMargin: height * 0.4
                        bottomMargin: height * 0.5
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: Math.max(win.lineIdx, 0)
                        highlight: Item {}
                        highlightMoveDuration: 450
                        highlightMoveVelocity: -1
                        preferredHighlightBegin: height * 0.4
                        preferredHighlightEnd: height * 0.4 + 40
                        // Follows the song, except for a few seconds after you scroll it yourself.
                        property bool following: true
                        highlightRangeMode: following ? ListView.ApplyRange : ListView.NoHighlightRange
                        onMovementStarted: { following = false; refollow.stop(); }
                        onMovementEnded: refollow.restart()
                        Timer { id: refollow; interval: 3500; onTriggered: { list.following = true; list.positionViewAtIndex(list.currentIndex, ListView.Center); } }
                        // New lyrics: jump straight to where the song is (no long scroll).
                        onCountChanged: Qt.callLater(() => { list.following = true; list.positionViewAtIndex(list.currentIndex, ListView.Center); })

                        delegate: Item {
                            id: line
                            required property var modelData
                            required property int index
                            readonly property bool now: index === win.lineIdx
                            readonly property bool past: index < win.lineIdx
                            width: list.width
                            height: words.implicitHeight + 4

                            Text {
                                id: words
                                x: 16
                                width: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                text: line.modelData[1] || "♪"
                                wrapMode: Text.Wrap
                                horizontalAlignment: Text.AlignHCenter
                                color: line.now ? Config.text : lineMouse.containsMouse ? Config.text : Config.textDim
                                opacity: line.now || lineMouse.containsMouse ? 1 : line.past ? 0.45 : 0.75
                                font.family: Config.font
                                font.pixelSize: Config.fontSize + 2
                                font.bold: line.now
                                scale: line.now ? 1.06 : 1
                                Behavior on opacity { NumberAnimation { duration: 250 } }
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                id: lineMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: win.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: { win.seekTo(line.modelData[0]); list.following = true; }
                            }
                        }
                    }

                    // Words without times.
                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 14
                        clip: true
                        visible: win.lines.length === 0 && (Player.lyrics?.plain ?? "") !== ""
                        contentHeight: plain.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        Text {
                            id: plain
                            width: parent.width
                            text: Player.lyrics?.plain ?? ""
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            color: Config.text
                            lineHeight: 1.25
                            font.family: Config.font
                            font.pixelSize: Config.fontSize + 1
                        }
                    }

                    // Loading / nothing found.
                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        visible: win.lines.length === 0 && (Player.lyrics?.plain ?? "") === ""
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Config.iMusic
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: 28
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Player.lyricsError !== "" ? Player.lyricsError
                                : Player.lyrics?.instrumental ? "Instrumental"
                                : Player.lyrics ? "No lyrics for this one"
                                : "Finding lyrics…"
                            color: Config.textDim
                            font.family: Config.font
                            font.pixelSize: Config.fontSize
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: Player.lyricsError !== ""
                            text: "Try again"
                            color: win.tint
                            font.family: Config.font
                            font.pixelSize: Config.fontSize - 1
                            font.underline: retryMouse.containsMouse
                            MouseArea { id: retryMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Player.retryLyrics() }
                        }
                    }

                    // Soft fade at the top and bottom edges.
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                        height: 36; radius: 12
                        visible: list.visible
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(Config.panelBg, 0.7) }
                            GradientStop { position: 1; color: "transparent" }
                        }
                    }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                        height: 36; radius: 12
                        visible: list.visible
                        gradient: Gradient {
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 1; color: Qt.alpha(Config.panelBg, 0.7) }
                        }
                    }
                }
            }
        }
    }
}
