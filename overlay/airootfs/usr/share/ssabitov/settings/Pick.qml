// Выпадающий список (открывается поверх окна)
import QtQuick

Rectangle {
    id: p
    property var model: []          // строки
    property int current: -1
    property string placeholder: "Выбрать"
    signal picked(int index)
    width: 220; height: 34; radius: 10
    color: ma.containsMouse ? Theme.cardHi : Theme.card
    border.color: Theme.stroke
    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34; elide: Text.ElideRight; text: p.current >= 0 && p.current < p.model.length ? p.model[p.current] : p.placeholder; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "⌄"; color: Theme.dim; font.pixelSize: 14; anchors.verticalCenterOffset: -3 }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: if (Sys.picker) Sys.picker.open(p, p.model, p.current, i => { p.current = i; p.picked(i) }) }
}
