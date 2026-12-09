// Основа страницы: шапка с большим значком и баннером + прокручиваемое содержимое
import QtQuick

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
        x: 0; y: 0; width: parent.width; height: 118; z: 5
        Image {   // баннер-пейзаж справа, растворяется в фоне
            anchors.right: parent.right; anchors.top: parent.top
            width: Math.min(parent.width, 820); height: width * 170 / 900
            source: Qt.resolvedUrl("banner.png"); sourceSize: Qt.size(900, 170); smooth: true; opacity: Theme.light ? 0.5 : 0.95
            fillMode: Image.Stretch
        }
        Rectangle {
            id: tile
            x: 28; y: 22; width: 72; height: 72; radius: 20
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(pg.info.c ? Qt.color(pg.info.c).r : 0.04, pg.info.c ? Qt.color(pg.info.c).g : 0.5, pg.info.c ? Qt.color(pg.info.c).b : 1, 0.42) }
                GradientStop { position: 1; color: Qt.rgba(pg.info.c ? Qt.color(pg.info.c).r : 0.04, pg.info.c ? Qt.color(pg.info.c).g : 0.5, pg.info.c ? Qt.color(pg.info.c).b : 1, 0.16) }
            }
            border.width: 1; border.color: "#2effffff"
            scale: 0.8; opacity: 0
            Component.onCompleted: tileIn.start()
            ParallelAnimation {
                id: tileIn
                NumberAnimation { target: tile; property: "scale"; to: 1; duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                NumberAnimation { target: tile; property: "opacity"; to: 1; duration: Theme.normal }
            }
            Image { anchors.centerIn: parent; source: pg.info.i ? Theme.iconW(pg.info.i) : ""; sourceSize: Qt.size(80, 80); width: 38; height: 38; smooth: true }
        }
        Column {
            x: 120; anchors.verticalCenter: tile.verticalCenter; spacing: 4
            width: parent.width - 150
            Text { text: pg.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 32; font.weight: Font.Bold }
            Text { visible: pg.subtitle !== ""; width: parent.width; elide: Text.ElideRight; text: pg.subtitle; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 }
        }
    }

    Flickable {
        id: fl
        anchors.top: head.bottom; anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        contentHeight: col.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2600; maximumFlickVelocity: 3200
        Column {
            id: col
            x: Math.max(24, (fl.width - width) / 2); y: 6
            width: Math.min(880, fl.width - 48)
            spacing: 20
        }
        Rectangle {
            visible: fl.contentHeight > fl.height
            x: fl.width - 8; width: 4; radius: 2; color: Theme.faint; opacity: fl.moving ? 0.8 : 0.0
            y: fl.visibleArea.yPosition * fl.height; height: fl.visibleArea.heightRatio * fl.height
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }
    }
}
