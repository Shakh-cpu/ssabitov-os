// Основа страницы: заголовок + прокрутка
import QtQuick

Flickable {
    id: pg
    property string title: ""
    property string subtitle: ""
    default property alias content: col.data
    contentHeight: col.height + 60
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Column {
        id: col
        x: Math.max(28, (pg.width - width) / 2); y: 26
        width: Math.min(720, pg.width - 56)
        spacing: 22
        Column {
            width: parent.width; spacing: 3
            Text { text: pg.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 24; font.weight: Font.Bold }
            Text { visible: pg.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: pg.subtitle; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
        }
    }
    // полоса прокрутки
    Rectangle {
        visible: pg.contentHeight > pg.height
        x: pg.width - 7; width: 4; radius: 2; color: Theme.faint; opacity: pg.moving ? 0.8 : 0.3
        y: pg.visibleArea.yPosition * pg.height; height: pg.visibleArea.heightRatio * pg.height
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }
}
