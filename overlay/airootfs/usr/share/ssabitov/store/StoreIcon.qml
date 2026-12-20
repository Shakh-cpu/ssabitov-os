// Значок программы: оригинальный значок из каталога Flathub (заранее скачан при сборке
// или из каталога Flathub на компьютере) → значок из темы → фирменная плитка с буквой
import Quickshell
import QtQuick

Item {
    id: si
    property var app: ({})
    property int size: 56
    width: size; height: size
    readonly property var srcs: {
        const a = app || {}, out = []
        if (!a.id) return out
        if (a.src === "web") out.push("file:///usr/share/ssabitov/store/web/" + a.id + ".svg")
        out.push("file:///usr/share/ssabitov/store/icons/" + a.id + ".png")
        out.push("file:///usr/share/ssabitov/store/icons/" + a.id + ".svg")
        if (a.src === "dl") { out.push("file:///opt/ssabitov-apps/" + a.id + "/icon.png"); out.push("file:///opt/ssabitov-apps/" + a.id + "/icon.svg") }
        const fh = String(a.fh || (a.src === "flatpak" ? a.id : "")).split("|").filter(x => x !== "")
        for (const f of fh) {
            out.push("file:///var/lib/flatpak/appstream/flathub/x86_64/active/icons/128x128/" + f + ".png")
            out.push("file:///var/lib/flatpak/exports/share/icons/hicolor/128x128/apps/" + f + ".png")
            out.push("file:///var/lib/flatpak/exports/share/icons/hicolor/scalable/apps/" + f + ".svg")
        }
        for (const n of [a.icon, a.id]) {
            if (!n) continue
            const p = Quickshell.iconPath(n, true)
            if (p && p !== "") out.push(p)
        }
        return out
    }
    property int k: 0
    onSrcsChanged: k = 0
    Image {
        id: im
        anchors.fill: parent
        source: si.k < si.srcs.length ? si.srcs[si.k] : ""
        sourceSize: Qt.size(si.size * 2, si.size * 2)
        asynchronous: true; smooth: true; mipmap: true
        fillMode: Image.PreserveAspectFit
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Sk.fast } }
        onStatusChanged: if (status === Image.Error) si.k++
    }
    // запасной вариант — плитка в цвете программы
    Rectangle {
        anchors.fill: parent; anchors.margins: si.size * 0.06
        visible: si.k >= si.srcs.length
        radius: width * 0.26
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(si.app.c || Sk.red, 1.25) }
            GradientStop { position: 1; color: Qt.darker(si.app.c || Sk.red, 1.6) }
        }
        border.color: "#22ffffff"
        Text {
            anchors.centerIn: parent
            text: String(si.app.name || "?").replace(/[^A-Za-zА-Яа-яЁё0-9]/g, "").slice(0, 1).toUpperCase() || "?"
            color: "white"; font.family: Sk.display; font.pixelSize: si.size * 0.42; font.weight: Font.Bold
        }
    }
}
