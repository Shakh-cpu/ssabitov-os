// Карточка программы на главной Store: цветная полоска, значок, описание, кнопка
import QtQuick

Rectangle {
    id: c
    property var app: ({})
    property var store: null
    readonly property bool inst: store ? store.isInst(app) : false
    readonly property bool busy: store ? store.busyWith(app) : false
    readonly property bool waiting: store ? store.queued(app) : false
    height: 150; radius: 18
    color: hm.containsMouse ? Theme.cardHi : Theme.card
    border.color: Theme.stroke
    Behavior on color { ColorAnimation { duration: 140 } }
    scale: hm.containsMouse ? 1.015 : 1
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true }
    // цвет программы — мягкий отсвет по карточке
    Rectangle {
        anchors.fill: parent; radius: parent.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(Qt.color(c.app.c || "#0a84ff").r, Qt.color(c.app.c || "#0a84ff").g, Qt.color(c.app.c || "#0a84ff").b, 0.2) }
        }
    }
    Rectangle {
        id: ib
        x: 16; y: 16; width: 58; height: 58; radius: 16
        color: Theme.light ? "#ffffff" : "#12ffffff"
        AppIcon { anchors.centerIn: parent; size: 46; icon: c.app.icon || ""; label: c.app.name || "?" }
    }
    Column {
        anchors { left: ib.right; leftMargin: 14; right: parent.right; rightMargin: 14; top: ib.top; topMargin: 2 }
        spacing: 3
        Text { width: parent.width; elide: Text.ElideRight; text: c.app.name; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.Bold }
        Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: c.app.desc || ""; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
    }
    Text {
        x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
        text: (c.app.src === "flatpak" ? "Flathub" : "Arch Linux") + (c.app.cat ? " · " + c.app.cat : "")
        color: Theme.faint; font.family: Theme.font; font.pixelSize: 11
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        spacing: 8
        Btn { visible: c.inst && !c.busy; text: "Удалить"; onClicked: c.store.act(c.app, "remove") }
        Btn {
            text: c.busy ? (c.store.jobP + "%") : c.waiting ? "В очереди" : c.inst ? "Открыть" : "Установить"
            primary: !c.inst || c.busy
            disabled: c.waiting
            onClicked: { if (c.busy) return; if (c.inst) c.store.launch(c.app); else c.store.act(c.app, "install") }
        }
    }
}
