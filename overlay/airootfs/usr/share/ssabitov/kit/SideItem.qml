// Строка боковой панели (как в Finder)
import QtQuick

Rectangle {
    id: s
    property string icon: ""
    property color iconColor: Theme.accent
    property string text: ""
    property string badge: ""
    property bool selected: false
    signal clicked()
    signal rightClicked(real x, real y)
    width: parent ? parent.width : 180; height: 30; radius: 7
    color: selected ? (Theme.light ? "#22000000" : "#30ffffff") : (ma.containsMouse ? Theme.hover : "transparent")
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Glyph { id: ic; x: 9; anchors.verticalCenter: parent.verticalCenter; name: s.icon; size: 16; color: s.iconColor }
    Text {
        anchors.left: ic.right; anchors.leftMargin: 8; anchors.right: bd.left; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
        text: s.text; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: s.selected ? Font.DemiBold : Font.Normal
    }
    Text { id: bd; anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; text: s.badge; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) s.rightClicked(m.x, m.y); else s.clicked() }
    }
}
