// Маленькая панель громкости (по клику на значок звука)
import QtQuick

Overlay {
    id: vp
    t: Os.panel === "volume" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    ns: "ssabitov-volume"
    Timer { id: volT; interval: 60; property real v; onTriggered: Os.setVolume(v) }
    Glass {
        anchors.right: parent.right; anchors.rightMargin: 96
        y: 38 - 8 * (1 - vp.t)
        width: 300; height: col.height + 26; radius: 18
        opacity: vp.t
        scale: 0.94 + 0.06 * Theme.backOut(vp.t)
        transformOrigin: Item.Top
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: 14; y: 13; width: parent.width - 28; spacing: 9
            Row {
                width: parent.width
                Text { text: "Звук"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.Bold; width: parent.width - 40 }
                Text { text: (Os.muted ? 0 : Os.volume) + "%"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; width: 40; horizontalAlignment: Text.AlignRight }
            }
            Row {
                spacing: 8; width: parent.width
                SSlider {
                    tick: true; width: parent.width - 46; icon: "speaker-dark"; value: Os.muted ? 0 : Os.volume
                    onMoved: v => { volT.v = v; if (!volT.running) volT.start() }
                    onReleased: v => Os.setVolume(v)
                }
                Rectangle {
                    width: 38; height: 30; radius: 15; color: Os.muted ? Theme.red : Theme.card
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Image { anchors.centerIn: parent; source: Theme.icon(Os.muted ? "volume-off" : "volume"); sourceSize: Qt.size(34, 34); width: 16; height: 16 }
                    MouseArea { anchors.fill: parent; onClicked: Os.toggleMute() }
                }
            }
            Text { visible: Os.sinks.length > 1; text: "Вывод"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
            Repeater {
                model: Os.sinks.length > 1 && vp.t > 0 ? Os.sinks : []
                SinkRow { width: col.width }
            }
        }
    }
}
