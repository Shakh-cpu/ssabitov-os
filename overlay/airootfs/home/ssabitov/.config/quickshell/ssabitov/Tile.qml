// Плитка пункта управления
import QtQuick

Rectangle {
    id: tl
    property string icon: ""
    property string title: ""
    property string sub: ""
    property bool active: false
    property bool disabled: false
    property bool chevron: false
    signal clicked()
    height: 62; radius: 16
    color: ma.containsMouse && !disabled ? Theme.cardHi : Theme.card
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    opacity: disabled ? 0.5 : 1
    scale: ma.pressed && !disabled ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
    Rectangle {
        id: dot
        x: 11; anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 38; radius: 19
        color: tl.active ? Theme.accent : (Theme.light ? "#22000000" : "#40ffffff")
        Behavior on color { ColorAnimation { duration: 220 } }
        Image {
            anchors.centerIn: parent
            source: tl.icon === "" ? "" : (tl.active ? Theme.iconW(tl.icon) : Theme.icon(tl.icon))
            sourceSize: Qt.size(40, 40); width: 19; height: 19
        }
    }
    Column {
        anchors.left: dot.right; anchors.leftMargin: 10
        anchors.right: parent.right; anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        Text { text: tl.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
        Text { text: tl.sub; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
    }
    Text {
        visible: tl.chevron
        anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter
        text: "›"; color: Theme.faint; font.pixelSize: 18
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !tl.disabled; onClicked: tl.clicked() }
}
