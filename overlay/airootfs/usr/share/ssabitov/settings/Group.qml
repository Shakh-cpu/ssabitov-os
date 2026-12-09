// Группа настроек: заголовок + стеклянная карточка со строками (каскадное появление)
import QtQuick

Column {
    id: g
    property string title: ""
    property string footer: ""
    default property alias rows: box.data
    width: parent ? parent.width : 600
    spacing: 8
    opacity: 0
    property real shift: 14
    transform: Translate { y: g.shift }
    Component.onCompleted: {
        let i = 0
        if (parent) for (let k = 0; k < parent.children.length; k++) if (parent.children[k] === g) { i = k; break }
        appearDelay.interval = Theme.reduceMotion ? 0 : Math.min(i, 8) * 45
        appearDelay.start()
    }
    Timer { id: appearDelay; onTriggered: gin.start() }
    ParallelAnimation {
        id: gin
        NumberAnimation { target: g; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
        NumberAnimation { target: g; property: "shift"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
    }
    Text {
        visible: g.title !== ""; leftPadding: 4
        text: g.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.DemiBold
    }
    Rectangle {
        width: parent.width; height: box.height
        radius: 18
        color: Sys.cardBg
        border.color: Sys.cardLine; border.width: 1
        Column { id: box; width: parent.width }
    }
    Text { visible: g.footer !== ""; width: parent.width; wrapMode: Text.WordWrap; text: g.footer; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12; leftPadding: 6; rightPadding: 6 }
}
