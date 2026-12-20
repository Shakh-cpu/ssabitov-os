// Док: закреплённые и запущенные приложения, увеличение под курсором, точки «открыто»
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: dockWin
    property real boot: 0
    // размер значка: из настроек, а если там «авто» — пропорционально высоте экрана (на 1080p ≈ 44 px, как на макете)
    readonly property int sz: Theme.dockSize > 0 ? Theme.dockSize : Math.max(34, Math.min(60, Math.round((screen ? screen.height : 1080) * 0.041)))
    readonly property int pad: Math.round(sz * 0.3)
    WlrLayershell.namespace: "ssabitov-dock"
    WlrLayershell.layer: Os.panel === "launcher" ? WlrLayer.Overlay : WlrLayer.Top
    // окно на всю ширину экрана (клики принимает только сам док — см. mask): окно не меняет размер, поэтому док не дрожит
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 150
    // место под док НЕ резервируем: развёрнутое окно занимает весь экран до низа,
    // а док прячется и выезжает, когда мышь у нижнего края (как в macOS)
    exclusiveZone: 0
    readonly property int zone: sz + pad * 2 + 14
    color: "transparent"
    // окно растянули на весь экран (оно залезает в зону дока) — док уезжает вниз;
    // подвести мышь к нижнему краю — вернётся
    readonly property bool covered: Os.windows.some(w => w.fl && w.vis && !w.min && !w.fs && w.wsh > 0 && w.y + w.h > w.wsy + w.wsh - zone + 6)
    property bool peek: false
    readonly property bool away: covered && !peek
    onCoveredChanged: if (!covered) peek = false
    mask: Region { item: dockWin.away ? edge : dockBg }
    Item { id: edge; anchors.bottom: parent.bottom; width: parent.width; height: 5
        HoverHandler { onHoveredChanged: if (hovered && dockWin.covered) dockWin.peek = true } }
    Timer { interval: 900; repeat: true; running: dockWin.peek; onTriggered: if (!hover.hovered && !dockHover.hovered) dockWin.peek = false }

    // список: Launchpad + закреплённые + запущенные незакреплённые + корзина
    readonly property var pinned: Os.dock.map(n => Os.app(n)).filter(a => a)
    readonly property var extra: {
        let out = [], seen = {}
        for (const w of Os.windows) {
            const a = Os.appById(w.app, w.title)
            const key = a ? a.name : (w.app || "?")
            if (seen[key] || (a && Os.dock.indexOf(a.name) !== -1)) continue
            seen[key] = true
            out.push(a ? a : { name: w.app || "Окно", icon: (w.app || "").toLowerCase(), ids: [(w.app || "").toLowerCase()], cmd: null })
        }
        return out
    }
    readonly property var items: [{ kind: "launcher", name: "Launchpad" }]
        .concat(pinned)
        .concat(extra.length ? [{ kind: "sep" }].concat(extra) : [])
        .concat([{ kind: "sep" }, { kind: "trash", name: "Корзина", icon: "user-trash" }])

    Glass {
        id: dockBg
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: (dockWin.away ? -(height + 30) : 10) - 100 * (1 - dockWin.boot)
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        HoverHandler { id: dockHover }
        height: dockWin.sz + dockWin.pad * 2
        width: row.width + dockWin.pad * 2
        radius: Math.round(dockWin.sz * 0.48)
        color: Theme.light ? "#c8f6f6f8" : "#a6181a22"
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    Row {
        id: row
        // по центру плавно, с той же кривой, что и фон и значки: иначе при закрытии окна ряд «подпрыгивает»
        x: Math.round((dockWin.width - width) / 2)
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        anchors.bottom: dockBg.bottom; anchors.bottomMargin: dockWin.pad
        spacing: Math.round(dockWin.sz * 0.34)
        HoverHandler { id: hover }
        move: Transition { NumberAnimation { properties: "x"; duration: 260; easing.type: Easing.OutCubic } }
        add: Transition {
            NumberAnimation { property: "scale"; from: 0; to: 1; duration: 320; easing.type: Easing.OutBack }
        }

        Repeater {
            model: dockWin.items
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool sep: modelData.kind === "sep"
                readonly property var wins: (!sep && !modelData.kind) ? Os.appWindows(modelData) : []
                readonly property bool running: wins.length > 0
                property real bounce: 0
                width: sep ? 1 : dockWin.sz; height: dockWin.sz

                readonly property real dist: Math.abs(hover.point.position.x - (x + width / 2))
                property real zoom: (!sep && hover.hovered && Theme.dockMagnify) ? 1 + 0.6 * Math.max(0, Math.cos(Math.min(1, dist / 140) * Math.PI / 2)) : 1
                Behavior on zoom { SpringAnimation { spring: 4.5; damping: 0.38; epsilon: 0.002 } }
                z: zoom
                opacity: Theme.clamp01(dockWin.boot * 2.4 - index * 0.07)

                Rectangle { visible: cell.sep; width: 1; height: dockWin.sz - 8; anchors.centerIn: parent; color: Theme.stroke }

                Item {
                    visible: !cell.sep
                    anchors.fill: parent
                    transformOrigin: Item.Bottom
                    scale: cell.zoom * (ma.pressed ? 0.9 : 1)
                    Behavior on scale { enabled: ma.pressed; NumberAnimation { duration: 90 } }
                    transform: Translate { y: cell.bounce }

                    // Launchpad
                    Rectangle {
                        visible: cell.modelData.kind === "launcher"
                        anchors.fill: parent; anchors.margins: 3
                        radius: 11; color: "#2bffffff"
                        Grid {
                            anchors.centerIn: parent; columns: 3; spacing: 4
                            Repeater {
                                model: 9
                                Rectangle {
                                    required property int index
                                    width: 8; height: 8; radius: 2.5
                                    color: ["#ff9f0a", "#a4d86e", "#ff6b5e", "#8e7dff", "#7fa8ff", "#ff8a3d", "#c77dff", "#3ccf91", "#37b7c9"][index]
                                }
                            }
                        }
                    }
                    AppIcon {
                        visible: cell.modelData.kind !== "launcher"
                        anchors.fill: parent; size: dockWin.sz
                        icon: cell.modelData.icon || ""
                        logo: cell.modelData.logo === true
                        label: cell.modelData.name || "?"
                    }
                }

                // точка «открыто» — только если окно реально существует
                Rectangle {
                    visible: !cell.sep
                    width: 4; height: 4; radius: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom; anchors.topMargin: 4
                    color: Theme.light ? "#cc000000" : "#f0ffffff"
                    opacity: cell.running ? 1 : 0
                    scale: cell.running ? 1 : 0.2
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                }

                // подсказка
                Rectangle {
                    property real t: (!cell.sep && ma.containsMouse && !ma.pressed) ? 1 : 0
                    Behavior on t { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    visible: t > 0.01
                    opacity: t
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -62 - 6 * t
                    width: tip.width + 20; height: 26; radius: 8
                    color: Theme.glassHi; border.color: Theme.stroke
                    Text { id: tip; anchors.centerIn: parent; text: cell.modelData.name || ""; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                }

                // подпрыгивание при запуске — пока окно не появится (максимум 5 раз)
                SequentialAnimation {
                    id: jump
                    loops: 5
                    NumberAnimation { target: cell; property: "bounce"; to: -22; duration: 230; easing.type: Easing.OutQuad }
                    NumberAnimation { target: cell; property: "bounce"; to: 0; duration: 370; easing.type: Easing.OutBounce }
                }
                onRunningChanged: if (running && jump.running) { jump.stop(); bounceHome.start() }
                NumberAnimation { id: bounceHome; target: cell; property: "bounce"; to: 0; duration: 200 }
                Connections {
                    target: Os
                    function onLaunched(name) { if (name === cell.modelData.name && !cell.running) jump.restart() }
                }

                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !cell.sep
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: m => {
                        const k = cell.modelData.kind
                        if (k === "launcher") { Os.toggle("launcher"); return }
                        if (k === "trash") { if (m.button === Qt.LeftButton) Os.run(["ssabitov-run", "files", "trash:"]); else Os.showMenu(dockWin.screen.width / 2 - 120, dockWin.screen.height - 190, [{ text: "Открыть корзину", action: "open" }, { text: "Очистить корзину", action: "empty", danger: true }], a => { if (a === "open") Os.run(["ssabitov-run", "files", "trash:"]); else Os.confirm("Очистить корзину?", "Файлы будут удалены навсегда.", "Очистить", true, () => Os.sh("gio trash --empty")) }); return }
                        const app = cell.modelData
                        if (m.button === Qt.MiddleButton) { if (app.cmd) { Os.run(app.cmd); Os.launched(app.name) } return }
                        if (m.button === Qt.RightButton) {
                            const p = cell.mapToItem(null, cell.width / 2, 0)
                            let it = []
                            if (app.cmd) it.push({ text: "Новое окно", action: "new" })
                            if (cell.running) { it.push({ text: "Показать окна", action: "overview" }); it.push({ sep: true }); it.push({ text: cell.wins.length > 1 ? "Закрыть все окна" : "Закрыть", action: "quit", danger: true }) }
                            if (it.length === 0) it.push({ text: "Открыть", action: "new" })
                            Os.showMenu(p.x + (dockWin.screen.width - dockWin.width) / 2 - 110, dockWin.screen.height - 160 - it.length * 30, it, a => {
                                if (a === "new") { if (app.cmd) { Os.run(app.cmd); Os.launched(app.name) } else Os.launch(app) }
                                if (a === "overview") Os.snap(() => Os.show("overview"))
                                if (a === "quit") for (const w of cell.wins) Os.closeWindow(w.id)
                            })
                            return
                        }
                        if (cell.running) {
                            const vis = cell.wins.filter(w => !w.min)
                            const target = vis.find(w => !w.focused) || cell.wins.find(w => w.min) || cell.wins[0]
                            Os.focusWindow(target)
                        } else Os.launch(app)
                    }
                }
            }
        }
    }
}
