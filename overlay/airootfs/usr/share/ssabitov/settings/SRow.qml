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
    height: Math.max(sub !== "" ? 74 : 60, txt.height + 26)
    Rectangle { visible: !r.first; x: r.icon !== "" ? 82 : 20; width: parent.width - x - 14; height: 1; color: Sys.cardLine }
    Rectangle {
        anchors.fill: parent; anchors.margins: 4; radius: 18
        color: Theme.hover; opacity: r.clickable && ma.containsMouse ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    Rectangle {
        visible: r.icon !== ""
        x: 20; anchors.verticalCenter: parent.verticalCenter
        width: 46; height: 46; radius: 14
        gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(r.iconBg, 1.22) } GradientStop { position: 1; color: Qt.darker(r.iconBg, 1.18) } }
        border.width: 1; border.color: "#22ffffff"
        Image { anchors.centerIn: parent; source: r.icon !== "" ? Theme.iconW(r.icon) : ""; sourceSize: Qt.size(48, 48); width: 26; height: 26; smooth: true }
    }
    Column {
        id: txt
        x: r.icon !== "" ? 82 : 22
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - slot.width - 30
        spacing: 2
        Text { width: parent.width; text: r.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.DemiBold; wrapMode: Text.WordWrap }
        Text { visible: r.sub !== ""; width: parent.width; text: r.sub; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14; wrapMode: Text.WordWrap }
    }
    MouseArea { id: ma; anchors.fill: parent; enabled: r.clickable; hoverEnabled: true; onClicked: r.clicked() }
    Row {
        id: slot
        anchors.right: parent.right; anchors.rightMargin: r.chevron ? 40 : 18
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
    Text { visible: r.chevron; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: "›"; color: Theme.dim; font.pixelSize: 24 }
}
