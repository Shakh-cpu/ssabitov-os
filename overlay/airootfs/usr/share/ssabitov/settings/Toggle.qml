// Переключатель вкл/выкл
import QtQuick

Rectangle {
    id: tg
    property bool on: false
    property bool disabled: false
    signal toggled()
    width: 60; height: 34; radius: 17
    color: on ? Theme.accent : (Theme.light ? "#33000000" : "#55ffffff")
    opacity: disabled ? 0.4 : 1
    Behavior on color { ColorAnimation { duration: 200 } }
    Rectangle {
        width: 28; height: 28; radius: 14; y: 3; color: "white"
        x: tg.on ? tg.width - width - 3 : 3
        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
    }
    MouseArea { anchors.fill: parent; enabled: !tg.disabled; onClicked: tg.toggled() }
}
