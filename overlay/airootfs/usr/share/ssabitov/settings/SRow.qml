// Строка настройки: значок, название, пояснение, элемент управления справа
import QtQuick

Item {
    id: r
    property string title: ""
    property string sub: ""
    property string icon: ""
    property color iconBg: Theme.accent
    property bool first: false
    property bool clickable: false
    property bool chevron: false
    default property alias control: slot.data
    signal clicked()
    width: parent ? parent.width : 600
    height: Math.max(sub !== "" ? 58 : 46, txt.height + 22)
    Rectangle { visible: !r.first; x: r.icon !== "" ? 52 : 14; width: parent.width - x; height: 1; color: Theme.stroke }
    Rectangle {
        anchors.fill: parent; anchors.margins: 3; radius: 9
        color: Theme.hover; opacity: r.clickable && ma.containsMouse ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    Rectangle {
        visible: r.icon !== ""
        x: 14; anchors.verticalCenter: parent.verticalCenter
        width: 26; height: 26; radius: 7; color: r.iconBg
        Image { anchors.centerIn: parent; source: r.icon !== "" ? Theme.iconW(r.icon) : ""; sourceSize: Qt.size(36, 36); width: 16; height: 16 }
    }
    Column {
        id: txt
        x: r.icon !== "" ? 52 : 16
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - slot.width - 30
        spacing: 2
        Text { width: parent.width; text: r.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; wrapMode: Text.WordWrap }
        Text { visible: r.sub !== ""; width: parent.width; text: r.sub; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; wrapMode: Text.WordWrap }
    }
    MouseArea { id: ma; anchors.fill: parent; enabled: r.clickable; hoverEnabled: true; onClicked: r.clicked() }
    Row {
        id: slot
        anchors.right: parent.right; anchors.rightMargin: r.chevron ? 30 : 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
    Text { visible: r.chevron; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "›"; color: Theme.faint; font.pixelSize: 20 }
}
