// Поле ввода
import QtQuick

Rectangle {
    id: f
    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    signal accepted()
    // forceActiveFocus() на поле передаёт фокус самому вводу
    onActiveFocusChanged: if (activeFocus) input.forceActiveFocus()
    width: 220; height: 30; radius: 7
    color: Theme.light ? "#ffffff" : "#26000000"
    border.color: input.activeFocus ? Theme.accent : Theme.stroke; border.width: input.activeFocus ? 2 : 1
    TextInput {
        id: input
        anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.fg; selectionColor: Theme.accent; clip: true
        font.family: Theme.font; font.pixelSize: 13
        echoMode: f.password ? TextInput.Password : TextInput.Normal
        Keys.onReturnPressed: f.accepted()
        Keys.onEnterPressed: f.accepted()
    }
    Text { anchors.left: parent.left; anchors.leftMargin: 9; anchors.verticalCenter: parent.verticalCenter; visible: input.text === "" && !input.activeFocus; text: f.placeholder; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
}
