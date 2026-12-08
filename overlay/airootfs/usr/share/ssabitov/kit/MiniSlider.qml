// Тонкий ползунок (0…1)
import QtQuick

Item {
    id: s
    property real value: 0
    property bool live: true
    signal moved(real v)
    width: 120; height: 16
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Theme.track
        Rectangle { width: parent.width * s.value; height: parent.height; radius: 2; color: Theme.accent } }
    Rectangle {
        x: s.value * (s.width - width); anchors.verticalCenter: parent.verticalCenter
        width: 14; height: 14; radius: 7; color: "white"; border.color: Theme.stroke
        scale: ma.pressed ? 1.2 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea {
        id: ma; anchors.fill: parent; anchors.margins: -4
        function upd(mx) { s.value = Math.max(0, Math.min(1, (mx - 4) / (s.width))); s.moved(s.value) }
        onPressed: m => upd(m.x); onPositionChanged: m => { if (pressed) upd(m.x) }
    }
}
