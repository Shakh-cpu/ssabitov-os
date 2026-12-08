import QtQuick
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    signal accepted()
    height: 30; radius: 7
    color: Theme.field; border.color: input.activeFocus ? Theme.accent : Theme.stroke; border.width: input.activeFocus ? 2 : 1
    TextInput { id: input; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter
        color: Theme.fg; selectionColor: Theme.accent; clip: true; font.family: Theme.font; font.pixelSize: 13
        Keys.onReturnPressed: f.accepted(); Keys.onEnterPressed: f.accepted() }
}
