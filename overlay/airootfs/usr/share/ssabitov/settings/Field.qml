// Поле ввода
import QtQuick

Rectangle {
    id: f
    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    property bool reveal: false
    signal accepted()
    // forceActiveFocus() на поле передаёт фокус самому вводу
    onActiveFocusChanged: if (activeFocus) input.forceActiveFocus()
    width: 220; height: 36; radius: 10
    color: Theme.light ? "#ffffff" : "#26000000"
    border.color: input.activeFocus ? Theme.accent : Theme.stroke; border.width: input.activeFocus ? 2 : 1
    TextInput {
        id: input
        anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: f.password ? 36 : 9
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.fg; selectionColor: Theme.accent; clip: true
        font.family: Theme.font; font.pixelSize: 14
        echoMode: (f.password && !f.reveal) ? TextInput.Password : TextInput.Normal
        Keys.onReturnPressed: f.accepted()
        Keys.onEnterPressed: f.accepted()
    }
    Text { anchors.left: parent.left; anchors.leftMargin: 9; anchors.verticalCenter: parent.verticalCenter; visible: input.text === "" && !input.activeFocus; text: f.placeholder; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
    // глазок: показать / скрыть пароль
    Rectangle {
        visible: f.password
        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
        width: 28; height: 28; radius: 8
        color: em.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Item {
            id: eye; anchors.centerIn: parent; width: 18; height: 18
            scale: em.pressed ? 0.85 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
            property color c: f.reveal ? Theme.accent : Theme.dim
            Rectangle { anchors.centerIn: parent; width: 18; height: 11; radius: 5.5; color: "transparent"; border.width: 1.6; border.color: eye.c }
            Rectangle { anchors.centerIn: parent; width: f.reveal ? 5 : 2; height: width; radius: width / 2; color: eye.c
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutBack } } }
            // перечёркивание, когда пароль виден
            Rectangle { anchors.centerIn: parent; width: f.reveal ? 0 : 21; height: 1.8; radius: 1; rotation: -40; color: eye.c
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
        }
        MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: f.reveal = !f.reveal }
    }
}
