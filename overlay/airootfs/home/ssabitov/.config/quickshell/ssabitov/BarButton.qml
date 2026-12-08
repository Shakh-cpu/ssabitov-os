// Кнопка в верхней панели
import QtQuick

Item {
    id: bb
    property string icon: ""
    property string label: ""
    property bool highlighted: false
    property real iconOpacity: 1
    default property alias extra: slot.data
    signal clicked()
    signal rightClicked()
    implicitWidth: Math.max(30, row.width + 14)
    height: 24
    Rectangle {
        anchors.fill: parent; radius: 6; color: Theme.barFg
        opacity: bb.highlighted ? 0.22 : (ma.pressed ? 0.26 : (ma.containsMouse ? 0.14 : 0))
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        scale: ma.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
        Image {
            visible: bb.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            source: bb.icon !== "" ? Theme.icon(bb.icon) : ""
            sourceSize: Qt.size(36, 36); width: 17; height: 17
            opacity: bb.iconOpacity
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        Item { id: slot; width: childrenRect.width; height: 24; visible: children.length > 0 }
        Text {
            visible: bb.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: bb.label; color: Theme.barFg
            font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium
        }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) bb.rightClicked(); else bb.clicked() }
    }
}
