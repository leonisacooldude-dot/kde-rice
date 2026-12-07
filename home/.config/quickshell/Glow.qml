// Soft "bloom" behind the windows listed in Config.glowApps.
// Sits just above the wallpaper, below all windows, and ignores the mouse.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

PanelWindow {
    required property ShellScreen modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}                       // click-through
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "qsbar-glow"
    visible: Config.glowApps.length > 0

    Item {
        id: canvas
        anchors.fill: parent

        // This screen's position, to turn KWin's global coordinates into local ones.
        readonly property int offsetX: modelData?.x ?? 0
        readonly property int offsetY: modelData?.y ?? 0

        // Spotify's glow follows its album art; fades between songs.
        readonly property bool useArt: Config.glowFollowsArt && ArtColor.valid
        property color artSpill: useArt ? ArtColor.glow : Config.glowColor
        property color artCore: useArt ? ArtColor.core : Config.glowCore
        Behavior on artSpill { ColorAnimation { duration: 700 } }
        Behavior on artCore { ColorAnimation { duration: 700 } }

        // Music reaction (Spotify only, while it plays): loudness widens and brightens the spill,
        // bass kicks flash the edge.
        readonly property bool reacting: Config.glowReactive && AudioLevel.spotifyPlaying
        readonly property real lv: AudioLevel.level * Config.glowReactAmount
        readonly property real kk: AudioLevel.kick * Config.glowReactAmount

        Repeater {
            model: KWin.glows
            delegate: Item {
                id: glow
                required property var modelData
                readonly property bool isSpotify: (modelData?.cls ?? "").includes("spotify")

                x: (modelData?.x ?? 0) - canvas.offsetX
                y: (modelData?.y ?? 0) - canvas.offsetY
                width: modelData?.w ?? 0
                height: modelData?.h ?? 0
                opacity: modelData?.active ? Config.glowStrength : Config.glowStrengthIdle

                RectangularShadow {   // wide soft spill
                    anchors.fill: parent
                    radius: Config.glowRadius
                    readonly property bool react: glow.isSpotify && canvas.reacting
                    blur: react ? Config.glowSize * (0.85 + 0.55 * canvas.lv + 0.2 * canvas.kk) : Config.glowSize
                    spread: react ? 6 + 14 * canvas.lv : 10
                    color: glow.isSpotify ? canvas.artSpill : Config.glowColor
                    opacity: react ? Math.min(1, 0.22 + 0.4 * canvas.lv + 0.3 * canvas.kk) : 0.4
                }
                RectangularShadow {   // bright halo right at the edge
                    anchors.fill: parent
                    radius: Config.glowRadius
                    readonly property bool react: glow.isSpotify && canvas.reacting
                    blur: 22
                    spread: react ? 1 + 6 * canvas.kk : 1
                    color: glow.isSpotify ? canvas.artCore : Config.glowCore
                    opacity: react ? Math.min(1, 0.5 + 0.25 * canvas.lv + 0.5 * canvas.kk) : 0.75
                }
            }
        }
    }
}
