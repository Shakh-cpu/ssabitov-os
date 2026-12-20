// Карточка программы на главной Store
import QtQuick

Item {
    id: c
    property var app: ({})
    property var store: null
    property int order: 0
    readonly property bool inst: store ? store.isInst(app) : false
    readonly property bool busy: store ? store.busyWith(app) : false
    readonly property bool waiting: store ? store.queued(app) : false
    readonly property color tint: c.app.c || Sk.red
    height: 184

    // появление: снизу вверх, по очереди
    opacity: 0
    property real shift: 14
    Component.onCompleted: appear.start()
    SequentialAnimation {
        id: appear
        PauseAnimation { duration: Sk.lite ? 0 : Math.min(c.order, 12) * 35 }
        ParallelAnimation {
            NumberAnimation { target: c; property: "opacity"; to: 1; duration: Sk.mid; easing.type: Easing.OutCubic }
            NumberAnimation { target: c; property: "shift"; to: 0; duration: Sk.mid; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        id: body
        width: parent.width; height: parent.height
        y: c.shift + (hm.containsMouse ? -3 : 0)
        Behavior on y { NumberAnimation { duration: Sk.fast; easing.type: Easing.OutCubic } }
        radius: 22
        color: hm.containsMouse ? Sk.cardHi : Sk.card
        border.color: hm.containsMouse ? Sk.lineHot : Sk.line
        Behavior on color { ColorAnimation { duration: Sk.fast } }
        Behavior on border.color { ColorAnimation { duration: Sk.fast } }
        clip: true
        // цветной отсвет программы в углу
        Rectangle {
            width: parent.width * 0.9; height: width; radius: width / 2
            x: -width * 0.45; y: -width * 0.55
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(Qt.color(c.tint).r, Qt.color(c.tint).g, Qt.color(c.tint).b, hm.containsMouse ? 0.22 : 0.13) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        // красная линия снизу при наведении
        Rectangle {
            anchors.bottom: parent.bottom; height: 2; radius: 1
            width: hm.containsMouse ? parent.width : 0; anchors.horizontalCenter: parent.horizontalCenter
            Behavior on width { NumberAnimation { duration: Sk.mid; easing.type: Easing.OutCubic } }
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: Sk.red } GradientStop { position: 1; color: "transparent" } }
        }
        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true }

        Rectangle {
            id: tile
            x: 18; y: 18; width: 64; height: 64; radius: 18
            color: "#0cffffff"; border.color: "#14ffffff"
            StoreIcon { anchors.centerIn: parent; size: 50; app: c.app; scale: hm.containsMouse ? 1.07 : 1
                Behavior on scale { NumberAnimation { duration: Sk.mid; easing.type: Easing.OutBack } } }
        }
        // «Хит»
        Rectangle {
            visible: !!c.app.top
            anchors.right: parent.right; anchors.rightMargin: 16; y: 18
            width: hit.width + 16; height: 22; radius: 11
            color: "#2a0d10"; border.color: "#5a1820"
            Text { id: hit; anchors.centerIn: parent; text: "ХИТ"; color: Sk.red; font.family: Sk.display; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }
        }
        Column {
            anchors { left: tile.right; leftMargin: 14; right: parent.right; rightMargin: c.app.top ? 66 : 16; top: tile.top; topMargin: 4 }
            spacing: 4
            Text { width: parent.width; elide: Text.ElideRight; text: c.app.name || ""; color: Sk.text; font.family: Sk.body; font.pixelSize: 16; font.weight: Font.ExtraBold }
            Text { width: parent.width; elide: Text.ElideRight; text: (c.app.cat || "") + "  ·  " + (c.app.src === "flatpak" ? "Flathub" : c.app.src === "web" ? "Веб-приложение" : c.app.steam ? "Steam" : c.app.src === "dl" ? "Сайт разработчика" : "Arch Linux"); color: Sk.faint; font.family: Sk.body; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
        Text {
            x: 18; y: tile.y + tile.height + 12; width: parent.width - 36
            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
            text: c.app.desc || ""; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13; lineHeight: 1.1
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
            spacing: 8
            SButton { visible: c.inst && !c.busy; kind: "danger"; icon: "trash_can_outline"; h: 34; onClicked: c.store.act(c.app, "remove") }
            SButton {
                h: 34
                kind: c.busy ? "primary" : c.waiting ? "ghost" : c.inst ? "done" : "primary"
                icon: c.busy || c.waiting ? "" : c.inst ? "open_in_new" : "download_outline"
                text: c.busy ? (c.store.jobP + "%") : c.waiting ? "В очереди" : c.inst ? "Открыть" : (c.app.src === "web" ? "Добавить" : "Установить")
                progress: c.busy ? c.store.jobP : -1
                disabled: c.waiting
                onClicked: { if (c.busy) return; if (c.inst) c.store.launch(c.app); else c.store.act(c.app, "install") }
            }
        }
    }
}
