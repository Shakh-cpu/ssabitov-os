// Строка звукового устройства
import QtQuick

Rectangle {
    id: r
    required property var modelData
    readonly property bool cur: modelData.name === Os.defaultSink
    height: 40; radius: 10
    color: ma.containsMouse ? Theme.card : "transparent"
    Rectangle {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        width: 18; height: 18; radius: 9
        color: r.cur ? Theme.blue : "transparent"; border.color: r.cur ? Theme.blue : "#88ffffff"; border.width: 2
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.fg; scale: r.cur ? 1 : 0; Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } }
    }
    Text {
        x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54; elide: Text.ElideRight
        text: r.modelData.desc; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: Os.setSink(r.modelData.name) }
}
