// Группа настроек: заголовок + карточка со строками
import QtQuick

Column {
    id: g
    property string title: ""
    property string footer: ""
    default property alias rows: box.data
    width: parent ? parent.width : 600
    spacing: 7
    Text { visible: g.title !== ""; text: g.title; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold; leftPadding: 4 }
    Rectangle {
        width: parent.width; height: box.height
        radius: 12
        color: Theme.light ? "#ffffff" : "#16ffffff"
        border.color: Theme.stroke; border.width: 1
        Column { id: box; width: parent.width }
    }
    Text { visible: g.footer !== ""; width: parent.width; wrapMode: Text.WordWrap; text: g.footer; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; leftPadding: 4; rightPadding: 4 }
}
