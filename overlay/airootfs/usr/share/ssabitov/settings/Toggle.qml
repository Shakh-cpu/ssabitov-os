// Переключатель вкл/выкл
import QtQuick

Rectangle {
    id: tg
    property bool on: false
    property bool disabled: false
    signal toggled()
    width: 46; height: 26; radius: 13
    color: on ? Theme.green : (Theme.light ? "#33000000" : "#55ffffff")
    opacity: disabled ? 0.4 : 1
    Behavior on color { ColorAnimation { duration: 200 } }
    Rectangle {
        width: 22; height: 22; radius: 11; y: 2; color: "white"
        x: tg.on ? tg.width - width - 2 : 2
        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
    }
    MouseArea { anchors.fill: parent; enabled: !tg.disabled; onClicked: tg.toggled() }
}
