// Кнопка-значок для панелей инструментов
import QtQuick

Rectangle {
    id: b
    property string icon: ""
    property int size: 17
    property bool active: false
    property bool disabled: false
    property color ink: active ? Theme.accent : Theme.fg
    property string tip: ""
    signal clicked()
    width: 30; height: 28; radius: 7
    color: ma.pressed ? Theme.cardHi : (ma.containsMouse || active ? Theme.hover : "transparent")
    opacity: disabled ? 0.35 : 1
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Glyph { anchors.centerIn: parent; name: b.icon; size: b.size; color: b.ink; scale: ma.pressed ? 0.88 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } } }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !b.disabled; onClicked: b.clicked() }
}
