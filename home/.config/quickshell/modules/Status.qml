// Volume, network, settings, power.
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Services.Pipewire
import qs
import qs.components

Pill {
    id: root
    padding: 3
    spacing: 1

    // ── Volume: scroll = change, left = mute, right = mixer ──
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    IconButton {
        id: vol
        glyph: root.muted ? Config.iVolMute
             : root.volume > 0.66 ? Config.iVolHigh
             : root.volume > 0.33 ? Config.iVolMid : Config.iVolLow
        label: hovered ? Math.round(root.volume * 100) + "%" : ""
        onClicked: m => {
            const s = root.sink;
            if (m.button === Qt.RightButton) Quickshell.execDetached(Config.cmdMixer);
            else if (s?.audio) s.audio.muted = !s.audio.muted;
        }
        onScrolled: w => {
            const s = root.sink;
            if (!s?.audio) return;
            const step = w.angleDelta.y > 0 ? Config.volumeStep : -Config.volumeStep;
            s.audio.volume = Math.max(0, Math.min(1, s.audio.volume + step));
        }
    }

    // ── Network: icon follows the connected device ──
    readonly property var netDevice: Networking.devices.values.find(d => d.connected) ?? null
    IconButton {
        glyph: !root.netDevice ? Config.iOffline
             : root.netDevice.type === DeviceType.Wifi ? Config.iWifi : Config.iWired
        color: root.netDevice ? Config.text : Config.textDim
        onClicked: Quickshell.execDetached(Config.cmdNetwork)
    }

    IconButton { glyph: Config.iSettings; onClicked: Quickshell.execDetached(Config.cmdSettings) }
    IconButton { glyph: Config.iPower; color: Config.accentAlt; onClicked: Quickshell.execDetached(Config.cmdPower) }
}
