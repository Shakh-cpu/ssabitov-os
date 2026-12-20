// Строка программы в поиске и в «Установленных»
import QtQuick

Rectangle {
    id: r
    property var app: ({})
    property var store: null
    readonly property bool inst: store ? store.isInst(app) : false
    readonly property bool busy: store ? store.busyWith(app) : false
    readonly property bool waiting: store ? store.queued(app) : false
    height: 72; radius: 14
    color: hm.containsMouse ? Theme.cardHi : Theme.card
    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true }
    AppIcon { id: ic; x: 14; anchors.verticalCenter: parent.verticalCenter; size: 44; icon: r.app.icon || ""; label: r.app.name || "?" }
    Column {
        anchors { left: ic.right; leftMargin: 14; right: btns.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 2
        Row {
            spacing: 8; width: parent.width
            Text { text: r.app.name; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width - badge.width - 8) }
            Rectangle {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: bt.width + 12; height: 18; radius: 9
                color: r.app.src === "flatpak" ? "#334a90e2" : "#331793d1"
                Text { id: bt; anchors.centerIn: parent; text: r.app.src === "flatpak" ? "Flathub" : "Arch"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold }
            }
        }
        Text { width: parent.width; elide: Text.ElideRight; text: r.app.desc || ""; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
        Text { visible: (r.app.ver || "") !== ""; text: "Версия " + r.app.ver; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
    }
    Row {
        id: btns
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Btn { visible: r.inst && !r.busy; text: "Удалить"; onClicked: r.store.act(r.app, "remove") }
        Btn {
            text: r.busy ? (r.store.jobP + "%") : r.waiting ? "В очереди" : r.inst ? "Открыть" : "Установить"
            primary: !r.inst || r.busy
            disabled: r.waiting
            onClicked: { if (r.busy) return; if (r.inst) r.store.launch(r.app); else r.store.act(r.app, "install") }
        }
    }
}
