// Строка меню
import QtQuick

Rectangle {
    id: mr
    property string text: ""
    property string hint: ""
    property bool danger: false
    signal clicked()
    width: parent ? parent.width : 240
    height: 28; radius: 7
    color: ma.containsMouse ? (danger ? Theme.red : Theme.accent) : "transparent"
    Behavior on color { ColorAnimation { duration: 90 } }
    Text {
        anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
        text: mr.text; color: ma.containsMouse ? "white" : (mr.danger ? (Theme.light ? "#d70015" : "#ff8a80") : Theme.fg)
        font.family: Theme.font; font.pixelSize: 13
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
        text: mr.hint; color: ma.containsMouse ? "#e6efff" : Theme.faint
        font.family: Theme.font; font.pixelSize: 12
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: mr.clicked() }
}
