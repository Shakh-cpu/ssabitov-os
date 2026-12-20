// Строка программы в поиске и в «Установленных»
import QtQuick

Rectangle {
    id: r
    property var app: ({})
    property var store: null
    readonly property bool inst: store ? store.isInst(app) : false
    readonly property bool busy: store ? store.busyWith(app) : false
    readonly property bool waiting: store ? store.queued(app) : false
    height: 80; radius: 20
    color: hm.containsMouse ? Sk.cardHi : Sk.card
    border.color: hm.containsMouse ? Sk.lineHot : Sk.line
    Behavior on color { ColorAnimation { duration: Sk.fast } }
    Behavior on border.color { ColorAnimation { duration: Sk.fast } }
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { NumberAnimation { duration: Sk.mid } }
    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true }
    Rectangle {
        id: tile
        x: 14; anchors.verticalCenter: parent.verticalCenter; width: 54; height: 54; radius: 16
        color: "#0cffffff"; border.color: "#14ffffff"
        StoreIcon { anchors.centerIn: parent; size: 42; app: r.app }
    }
    Column {
        anchors { left: tile.right; leftMargin: 14; right: btns.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 3
        Row {
            spacing: 8; width: parent.width
            Text { text: r.app.name || ""; color: Sk.text; font.family: Sk.body; font.pixelSize: 15; font.weight: Font.ExtraBold; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width - badge.width - 8) }
            Rectangle {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: bt.width + 14; height: 19; radius: 10
                color: r.app.src === "flatpak" ? "#1a1424" : r.app.src === "web" ? "#101c24" : "#14181f"; border.color: Sk.line
                Text { id: bt; anchors.centerIn: parent; text: r.app.src === "flatpak" ? "Flathub" : r.app.src === "web" ? "Веб" : r.app.steam ? "Steam" : r.app.src === "dl" ? "Сайт" : "Arch"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 10; font.weight: Font.Bold }
            }
        }
        Text { width: parent.width; elide: Text.ElideRight; text: r.app.desc || ""; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13 }
        Text { visible: (r.app.ver || "") !== ""; text: "Версия " + r.app.ver; color: Sk.faint; font.family: Sk.body; font.pixelSize: 11 }
    }
    Row {
        id: btns
        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        SButton { visible: r.inst && !r.busy; kind: "danger"; icon: "trash_can_outline"; h: 34; onClicked: r.store.act(r.app, "remove") }
        SButton {
            h: 34
            kind: r.busy ? "primary" : r.waiting ? "ghost" : r.inst ? "done" : "primary"
            icon: r.busy || r.waiting ? "" : r.inst ? "open_in_new" : "download_outline"
            text: r.busy ? (r.store.jobP + "%") : r.waiting ? "В очереди" : r.inst ? "Открыть" : (r.app.src === "web" ? "Добавить" : "Установить")
            progress: r.busy ? r.store.jobP : -1
            disabled: r.waiting
            onClicked: { if (r.busy) return; if (r.inst) r.store.launch(r.app); else r.store.act(r.app, "install") }
        }
    }
}
