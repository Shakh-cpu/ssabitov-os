// Стрелочные часы — неоновый циферблат
import QtQuick

Item {
    id: f
    property real h: 0
    property real m: 0
    property real s: 0
    property bool night: false
    readonly property color neon: night ? "#7c5cff" : "#00c2ff"
    width: 120; height: 120
    Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.light ? "#ffffff" : "#0e1530"
        border.width: 3; border.color: f.neon }
    Rectangle { anchors.fill: parent; anchors.margins: -5; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(f.neon.r, f.neon.g, f.neon.b, 0.28) }
    Repeater {
        model: 12
        Item { required property int index; anchors.fill: parent; rotation: index * 30
            Rectangle { x: f.width / 2 - width / 2; y: 9; width: index % 3 === 0 ? 4 : 2; height: index % 3 === 0 ? 9 : 5; radius: width / 2; color: index % 3 === 0 ? f.neon : (Theme.light ? "#8890aa" : "#5d6690") } }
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
    Hand { width: 5; len: 0.26; angle: (f.h % 12) * 30 + f.m * 0.5; color: Theme.light ? "#10162e" : "#ffffff" }
    Hand { width: 3; len: 0.38; angle: f.m * 6 + f.s * 0.1; color: f.neon }
    Hand { width: 1.5; len: 0.43; angle: f.s * 6; color: "#ff3d81"; visible: !Theme.lite }
    Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: "#ff3d81"; border.width: 2; border.color: Theme.light ? "white" : "#0e1530" }
}
