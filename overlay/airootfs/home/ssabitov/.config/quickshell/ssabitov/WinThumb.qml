// Миниатюра окна: кусок снимка экрана, где находится окно; для свёрнутых — иконка
import Quickshell
import QtQuick

Item {
    id: th
    property var win: null
    readonly property var a: win ? Os.appById(win.app, win.title) : null
    readonly property real sw: Quickshell.screens.length ? Quickshell.screens[0].width : 1920
    readonly property real sh: Quickshell.screens.length ? Quickshell.screens[0].height : 1080
    readonly property bool hasShot: Os.snapOk && win && win.vis && !win.min && win.w > 0
    clip: true

    Rectangle { anchors.fill: parent; radius: 10; color: "#33000000" }

    // окно целиком вписываем в карточку с сохранением пропорций
    Item {
        id: frame
        visible: th.hasShot
        readonly property real k: th.win ? Math.min(th.width / Math.max(1, th.win.w), th.height / Math.max(1, th.win.h + (th.win.dh || 0))) : 1
        width: th.win ? th.win.w * k : 0
        height: th.win ? (th.win.h + (th.win.dh || 0)) * k : 0
        anchors.centerIn: parent
        clip: true
        Image {
            source: th.hasShot ? "file://" + Os.snapFile + "?" + Os.snapTick : ""
            asynchronous: true
            cache: true
            smooth: true
            x: th.win ? -th.win.x * frame.k : 0
            y: th.win ? -(th.win.y + th.win.wy - th.win.dh) * frame.k : 0
            width: th.sw * frame.k
            height: th.sh * frame.k
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
    }
    // свёрнутое окно или окно на другом рабочем столе
    AppIcon {
        visible: !th.hasShot
        anchors.centerIn: parent
        size: Math.min(th.width, th.height) * 0.55
        icon: th.a ? th.a.icon : (th.win ? (th.win.app || "").toLowerCase() : "")
        logo: th.a ? th.a.logo === true : false
        label: th.a ? th.a.name : (th.win ? th.win.app || "?" : "?")
        dimmed: th.win ? th.win.min : false
    }
    // маленький значок приложения в углу миниатюры
    AppIcon {
        visible: th.hasShot
        anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 4
        size: 30
        icon: th.a ? th.a.icon : (th.win ? (th.win.app || "").toLowerCase() : "")
        logo: th.a ? th.a.logo === true : false
        label: th.a ? th.a.name : "?"
    }
}
