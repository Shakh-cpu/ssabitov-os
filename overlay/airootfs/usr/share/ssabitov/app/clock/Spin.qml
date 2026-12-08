// Выбор числа: колесо мыши, стрелки, перетаскивание
import QtQuick

Item {
    id: s
    property int value: 0
    property int max: 59
    property int step: 1
    width: 92; height: 150
    function set(v) { value = ((v % (max + 1)) + (max + 1)) % (max + 1) }
    Glyph { anchors.horizontalCenter: parent.horizontalCenter; y: 0; name: "chevron_up"; size: 26; color: Theme.dim
        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: s.set(s.value + s.step); onPressAndHold: rep.start(); onReleased: rep.stop() } }
    Text {
        id: num; anchors.centerIn: parent; text: App.pad(s.value)
        color: Theme.fg; font.family: Theme.font; font.pixelSize: 58; font.weight: Font.Light; font.features: { "tnum": 1 }
        Behavior on text { SequentialAnimation { NumberAnimation { target: num; property: "scale"; to: 0.9; duration: 60 } NumberAnimation { target: num; property: "scale"; to: 1; duration: Theme.normal; easing.type: Easing.OutBack } } }
    }
    Glyph { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; name: "chevron_down"; size: 26; color: Theme.dim
        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: s.set(s.value - s.step) } }
    Timer { id: rep; interval: 90; repeat: true; onTriggered: s.set(s.value + s.step) }
    MouseArea {
        anchors.fill: num; property real y0
        onPressed: m => y0 = m.y
        onPositionChanged: m => { const d = Math.round((y0 - m.y) / 14); if (d !== 0) { s.set(s.value + d * s.step); y0 = m.y } }
        onWheel: w => s.set(s.value + (w.angleDelta.y > 0 ? s.step : -s.step))
    }
}
