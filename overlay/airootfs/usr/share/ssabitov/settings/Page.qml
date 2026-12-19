// Основа страницы: шапка с большим значком и баннером + прокручиваемое содержимое
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: pg
    property string title: ""
    property string subtitle: ""
    default property alias content: col.data
    property alias contentY: fl.contentY
    readonly property var info: Sys.pageInfo(Sys.page)

    // ---------- шапка ----------
    Item {
        id: head
        x: 0; y: 0; width: parent.width; height: 150; z: 5
        Rectangle {
            id: tile
            x: 34; y: 30; width: 96; height: 96; radius: 28
            readonly property color base: pg.info.c ? Qt.color(pg.info.c) : Theme.accent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(tile.base, 1.28) }
                GradientStop { position: 1; color: Qt.darker(tile.base, 1.12) }
            }
            border.width: 1; border.color: "#38ffffff"
            Rectangle {   // мягкий блик сверху
                x: 3; y: 3; width: parent.width - 6; height: parent.height / 2; radius: 25
                gradient: Gradient { GradientStop { position: 0; color: "#30ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
            }
            Image { anchors.centerIn: parent; source: pg.info.i ? Theme.iconW(pg.info.i) : ""; sourceSize: Qt.size(112, 112); width: 54; height: 54; smooth: true }
        }
        Column {
            x: 156; anchors.verticalCenter: tile.verticalCenter; spacing: 6
            width: parent.width - 260
            Text { text: pg.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 40; font.weight: Font.Bold }
            Text { visible: pg.subtitle !== ""; width: parent.width; elide: Text.ElideRight; text: pg.subtitle; color: Theme.dim; font.family: Theme.font; font.pixelSize: 15 }
        }
    }

    Flickable {
        ScrollBar.vertical: ThinBar {}
        id: fl
        anchors.top: head.bottom; anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        contentHeight: col.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2600; maximumFlickVelocity: 3200
        Column {
            id: col
            x: Math.max(24, (fl.width - width) / 2); y: 4
            width: Math.min(900, fl.width - 56)
            spacing: 22
        }
    }
}
