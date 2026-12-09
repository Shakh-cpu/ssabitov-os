// Кнопка
import QtQuick

Rectangle {
    id: b
    property string text: ""
    property bool primary: false
    property bool danger: false
    property bool busy: false
    property bool disabled: false
    signal clicked()
    height: 34; radius: 10
    width: lbl.width + 30
    color: danger ? Theme.red : primary ? Theme.accent : (ma.containsMouse ? Theme.cardHi : Theme.card)
    border.color: primary || danger ? "transparent" : Theme.stroke
    opacity: disabled ? 0.45 : (ma.pressed ? 0.8 : 1)
    Behavior on color { ColorAnimation { duration: 120 } }
    Text { id: lbl; anchors.centerIn: parent; text: b.busy ? "…" : b.text; color: b.primary || b.danger ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !b.disabled && !b.busy; onClicked: b.clicked() }
}
