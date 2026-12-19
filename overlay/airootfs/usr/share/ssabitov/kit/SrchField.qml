// Поле поиска с лупой и крестиком
import QtQuick

Rectangle {
    id: f
    property alias text: input.text
    property string placeholder: "Поиск"
    property alias input: input
    signal accepted()
    width: 200; height: 28; radius: 8
    color: Theme.light ? "#e3e3e8" : "#2d2e37"
    border.color: input.activeFocus ? Theme.accent : "transparent"; border.width: 2
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    Glyph { id: lp; x: 8; anchors.verticalCenter: parent.verticalCenter; name: "magnify"; size: 15; color: Theme.faint }
    TextInput {
        id: input
        anchors.left: lp.right; anchors.leftMargin: 5; anchors.right: cl.left; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
        color: Theme.fg; selectionColor: Theme.accent; clip: true; font.family: Theme.font; font.pixelSize: 13
        Keys.onReturnPressed: f.accepted()
        Keys.onEscapePressed: { text = ""; focus = false }
    }
    Text { anchors.left: input.left; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: f.placeholder; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
    Glyph { id: cl; anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; name: "close_circle"; size: 14; color: Theme.faint; visible: input.text !== ""
        MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: input.text = "" } }
}
