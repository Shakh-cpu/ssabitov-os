// Стрелочные часы
import QtQuick

Item {
    id: f
    property real h: 0
    property real m: 0
    property real s: 0
    property bool night: false
    width: 120; height: 120
    Rectangle { anchors.fill: parent; radius: width / 2; color: f.night ? "#1c1c1e" : "#f5f5f7"; border.color: Theme.stroke; border.width: 1 }
    Repeater {
        model: 12
        Item { required property int index; anchors.fill: parent; rotation: index * 30
            Rectangle { x: f.width / 2 - width / 2; y: 6; width: index % 3 === 0 ? 3 : 2; height: index % 3 === 0 ? 10 : 6; radius: 1; color: f.night ? "#e5e5ea" : "#3a3a3c" } }
    }
    component Hand: Rectangle {
        property real angle: 0
        property real len: 0.3
        x: f.width / 2 - width / 2; y: f.height / 2 - height + width / 2
        height: f.height * len; radius: width / 2
        transformOrigin: Item.Bottom
        rotation: angle
        antialiasing: true
    }
    Hand { width: 4; len: 0.27; angle: (f.h % 12) * 30 + f.m * 0.5; color: f.night ? "white" : "#1c1c1e" }
    Hand { width: 3; len: 0.38; angle: f.m * 6 + f.s * 0.1; color: f.night ? "white" : "#1c1c1e" }
    Hand { width: 1.5; len: 0.42; angle: f.s * 6; color: Theme.orange; visible: !Theme.lite }
    Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: Theme.orange }
}
