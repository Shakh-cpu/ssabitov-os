// Ползунок как в macOS: тянется мышью и колесом, плавно догоняет значение
import QtQuick
import Quickshell

Item {
    id: sl
    property real value: 50
    property string icon: ""
    property bool tick: false       // тихий «тик» при отпускании (для громкости)
    property bool live: true        // применять сразу при движении
    signal moved(real v)
    signal released(real v)
    height: 30
    function playTick() { if (sl.tick) tickT.restart() }
    // небольшая задержка: громкость успевает примениться до звука; колесо не засыпает звуками
    Timer { id: tickT; interval: 140; onTriggered: Quickshell.execDetached(["ssabitov-sound", "volume", String(Math.round(sl.value))]) }
    property real shown: value
    Behavior on shown { enabled: !ma.pressed; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Rectangle {
        id: track
        anchors.fill: parent; radius: height / 2
        color: Theme.track
        clip: true
        Rectangle {
            width: Math.max(track.height, track.width * sl.shown / 100)
            height: parent.height; radius: height / 2
            color: "#ffffff"
            border.color: Theme.light ? "#26000000" : "transparent"; border.width: 1
        }
        Image {
            x: 8; anchors.verticalCenter: parent.verticalCenter
            visible: sl.icon !== ""
            source: sl.icon !== "" ? Theme.icon(sl.icon) : ""
            sourceSize: Qt.size(34, 34); width: 17; height: 17
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        function upd(mx) { sl.value = Math.max(0, Math.min(100, mx / width * 100)); sl.shown = sl.value; sl.moved(sl.value) }
        onPressed: m => upd(m.x)
        onPositionChanged: m => { if (pressed) upd(m.x) }
        onReleased: { sl.released(sl.value); sl.playTick() }
        onWheel: w => { sl.value = Math.max(0, Math.min(100, sl.value + (w.angleDelta.y > 0 ? 5 : -5))); sl.moved(sl.value); sl.released(sl.value); sl.playTick() }
    }
}
