// Переключатель-сегменты с плавающей подложкой
import QtQuick

Rectangle {
    id: s
    property var model: []
    property int current: 0
    property int itemWidth: 72
    signal picked(int index)
    width: model.length * itemWidth + 4; height: 28; radius: 8
    color: Theme.light ? "#e0e0e6" : "#2d2e37"
    Rectangle {
        x: 2 + s.current * s.itemWidth; y: 2; width: s.itemWidth; height: parent.height - 4; radius: 6
        color: Theme.light ? "#ffffff" : "#4a4b56"
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    }
    Row {
        x: 2; y: 2
        Repeater {
            model: s.model
            Item {
                required property string modelData
                required property int index
                width: s.itemWidth; height: s.height - 4
                Text { anchors.centerIn: parent; text: parent.modelData; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12; font.weight: s.current === parent.index ? Font.DemiBold : Font.Normal }
                MouseArea { anchors.fill: parent; onClicked: { s.current = parent.index; s.picked(parent.index) } }
            }
        }
    }
}
