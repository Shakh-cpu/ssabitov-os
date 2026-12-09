// Кнопка «копировать» (значок двух листов; после нажатия — галочка)
import QtQuick

Rectangle {
    id: c
    property string value: ""
    property bool done: false
    width: 38; height: 36; radius: 10
    color: ma.containsMouse ? "#22ffffff" : "#12ffffff"
    border.width: 1; border.color: Sys.cardLine
    Behavior on color { ColorAnimation { duration: 110 } }
    scale: ma.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    Item {
        visible: !c.done; anchors.centerIn: parent; width: 16; height: 16
        Rectangle { x: 4; y: 0; width: 11; height: 11; radius: 2.5; color: "transparent"; border.width: 1.5; border.color: Theme.fg }
        Rectangle { x: 0; y: 4; width: 11; height: 11; radius: 2.5; color: Sys.cardBg; border.width: 1.5; border.color: Theme.fg }
    }
    Text { visible: c.done; anchors.centerIn: parent; text: "✓"; color: Theme.green; font.pixelSize: 17; font.weight: Font.Bold }
    Timer { id: t; interval: 1100; onTriggered: c.done = false }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true
        enabled: c.value !== "" && c.value !== "—"
        onClicked: { Sys.run(["wl-copy", c.value]); c.done = true; t.restart() }
    }
}
