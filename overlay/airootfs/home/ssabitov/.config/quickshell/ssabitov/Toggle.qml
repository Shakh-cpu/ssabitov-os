// Переключатель вкл/выкл
import QtQuick

Rectangle {
    id: tg
    property bool on: false
    property bool disabled: false
    signal toggled()
    width: 50; height: 28; radius: 14
    color: on ? Theme.green : (Theme.light ? "#33000000" : "#55ffffff")
    opacity: disabled ? 0.4 : 1
    Behavior on color { ColorAnimation { duration: 200 } }
    Rectangle {
        width: 24; height: 24; radius: 12; y: 2; color: "white"
        x: tg.on ? tg.width - width - 2 : 2
        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
    }
    MouseArea { anchors.fill: parent; enabled: !tg.disabled; onClicked: tg.toggled() }
}
