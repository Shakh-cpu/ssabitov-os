// Стеклянная панель с мягкой тенью и бликом
import QtQuick

Item {
    id: g
    property real radius: 18
    property color color: Theme.glass
    property bool shadow: true
    default property alias content: inner.data
    // тень (несколько полупрозрачных слоёв — дёшево даже без видеокарты)
    Repeater {
        model: g.shadow ? 3 : 0
        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: -(index + 1) * 3
            anchors.topMargin: -(index + 1) * 2
            anchors.bottomMargin: -(index + 1) * 5
            radius: g.radius + (index + 1) * 3
            color: "#000000"
            opacity: 0.09 - index * 0.025
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: g.radius
        color: g.color
        border.color: Theme.stroke; border.width: 1
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            height: Math.min(parent.height / 2, 60); radius: g.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "#14ffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
    }
    Item { id: inner; anchors.fill: parent }
}
