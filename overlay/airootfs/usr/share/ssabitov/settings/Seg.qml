// Сегментированный переключатель
import QtQuick

Rectangle {
    id: sg
    property var model: []
    property int current: 0
    signal picked(int index)
    height: 34; radius: 10
    width: row.width + 4
    color: Theme.light ? "#14000000" : "#1fffffff"
    Rectangle {
        y: 2; height: 30; radius: 8
        x: 2 + (row.children[sg.current] ? row.children[sg.current].x : 0)
        width: row.children[sg.current] ? row.children[sg.current].width : 0
        color: Theme.light ? "#ffffff" : "#5c6070"
        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    }
    Row {
        id: row
        x: 2; y: 2
        Repeater {
            model: sg.model
            Item {
                required property var modelData
                required property int index
                width: Math.max(56, lbl.width + 28); height: 30
                Text { id: lbl; anchors.centerIn: parent; text: modelData; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: index === sg.current ? Font.DemiBold : Font.Normal }
                MouseArea { anchors.fill: parent; onClicked: { sg.current = index; sg.picked(index) } }
            }
        }
    }
}
