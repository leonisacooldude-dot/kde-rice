// Little cava bar visualiser (services/AudioLevel.qml), mirrored around the middle.
// As many 3 px bars as fit in its width; flat dots while nothing plays.
import QtQuick
import qs
import qs.services

Item {
    id: root
    property color colorTop: Config.accent
    property color colorBottom: Config.accentAlt
    readonly property int barW: 3
    readonly property int gap: 2
    readonly property int count: Math.max(0, Math.floor((width + gap) / (barW + gap)))

    Row {
        anchors.centerIn: parent
        spacing: root.gap
        Repeater {
            model: root.count
            Rectangle {
                required property int index
                // spread the 24 bands over however many bars fit
                readonly property real v: {
                    const b = AudioLevel.bars;
                    if (!b.length) return 0;
                    const raw = b[Math.min(b.length - 1, Math.floor(index * b.length / root.count))];
                    // Lift the quiet parts (a curve) and scale up, so small sounds still move the bars.
                    return Math.min(1, Math.pow(raw, 0.6) * Config.mediaVisualiserGain);
                }
                width: root.barW
                height: Math.max(root.barW, Math.round(v * root.height))
                radius: root.barW / 2
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {
                    GradientStop { position: 0; color: root.colorTop }
                    GradientStop { position: 0.5; color: root.colorBottom }
                    GradientStop { position: 1; color: root.colorTop }
                }
                opacity: 0.55 + 0.45 * v
            }
        }
    }
}
