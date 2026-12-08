// Рабочий стол: свободные иконки, перетаскивание, рамка выделения, контекстное меню
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: desk
    property real boot: 0
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "ssabitov-desktop"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    readonly property int cellW: 96
    readonly property int cellH: 104
    property var sel: ({})               // выделенные файлы
    property var live: ({})              // позиции во время перетаскивания
    property bool dragging: false

    function selected(f) { return sel[f] === true }
    function select(list, add) {
        let s = add ? Object.assign({}, sel) : {}
        for (const f of list) s[f] = true
        sel = s
    }
    function selectedFiles() { return Object.keys(sel).filter(k => sel[k]) }

    // позиция иконки: сохранённая или свободное место справа сверху (как в macOS)
    function slotPos(i) {
        const rows = Math.max(1, Math.floor((height - 140) / cellH))
        return [width - cellW - 16 - Math.floor(i / rows) * cellW, 42 + (i % rows) * cellH]
    }
    function posOf(file, index) {
        if (live[file]) return live[file]
        const p = Os.deskPos[file]
        if (p) return [Math.max(0, Math.min(width - cellW, p[0])), Math.max(32, Math.min(height - cellH - 80, p[1]))]
        let k = 0
        for (let i = 0; i < index; i++) if (!Os.deskPos[Os.deskItems[i].file]) k++
        return slotPos(k)
    }
    function iconFor(it) {
        if (it.type === "dir") return "folder"
        if (it.type === "app") return it.icon
        const e = it.file.split(".").pop().toLowerCase()
        if (["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg"].indexOf(e) !== -1) return "image-x-generic"
        if (["mp4", "mkv", "webm", "avi", "mov"].indexOf(e) !== -1) return "video-x-generic"
        if (["mp3", "ogg", "flac", "wav", "m4a"].indexOf(e) !== -1) return "audio-x-generic"
        if (e === "pdf") return "application-pdf"
        if (["zip", "rar", "7z", "tar", "gz", "xz", "zst"].indexOf(e) !== -1) return "package-x-generic"
        if (["exe", "msi"].indexOf(e) !== -1) return "application-x-ms-dos-executable"
        if (["sh", "py"].indexOf(e) !== -1) return "application-x-shellscript"
        return "text-x-generic"
    }
    function arrange() {
        let p = {}
        Os.deskItems.forEach((it, i) => { const s = slotPos(i); p[it.file] = s })
        Os.deskPos = p; Os.saveDeskPos()
    }

    // ---------- фон: рамка выделения + меню ----------
    MouseArea {
        id: bg
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point a
        property bool band: false
        onPressed: m => {
            if (m.button === Qt.RightButton) return
            a = Qt.point(m.x, m.y); band = true
            if (!(m.modifiers & Qt.ControlModifier)) desk.sel = {}
            rubber.x = m.x; rubber.y = m.y; rubber.width = 0; rubber.height = 0
        }
        onPositionChanged: m => {
            if (!band) return
            rubber.x = Math.min(a.x, m.x); rubber.y = Math.min(a.y, m.y)
            rubber.width = Math.abs(m.x - a.x); rubber.height = Math.abs(m.y - a.y)
            let hit = []
            for (let i = 0; i < icons.count; i++) {
                const it = icons.itemAt(i)
                if (!it) continue
                if (it.x < rubber.x + rubber.width && it.x + it.width > rubber.x && it.y < rubber.y + rubber.height && it.y + it.height > rubber.y) hit.push(it.modelData.file)
            }
            desk.select(hit, (m.modifiers & Qt.ControlModifier))
        }
        onReleased: band = false
        onClicked: m => {
            if (m.button !== Qt.RightButton) return
            desk.sel = {}
            const px = m.x, py = m.y
            Os.showMenu(m.x, m.y, [
                { text: "Новая папка", action: "folder" },
                { text: "Открыть терминал здесь", action: "term" },
                { text: "Открыть папку рабочего стола", action: "open" },
                { sep: true },
                { text: "Упорядочить значки", action: "arrange" },
                { text: "Сменить обои…", action: "wall" }
            ], act => {
                if (act === "folder") Os.newFolder(px - desk.cellW / 2, py - 30)
                if (act === "term") Os.run(["foot", "-D", Os.deskDir])
                if (act === "open") Os.run(["ssabitov-run", "files", Os.deskDir])
                if (act === "arrange") desk.arrange()
                if (act === "wall") Os.show("wall")
            })
        }
    }

    // синяя рамка выделения
    Rectangle {
        id: rubber
        visible: opacity > 0.01
        opacity: bg.band && (width > 3 || height > 3) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        color: "#330a84ff"
        border.color: "#cc4da3ff"; border.width: 1
        radius: 3
    }

    // ---------- значки ----------
    Repeater {
        id: icons
        model: Os.deskItems
        Item {
            id: ic
            required property var modelData
            required property int index
            readonly property var p: desk.posOf(modelData.file, index)
            readonly property bool isSel: desk.selected(modelData.file)
            readonly property bool held: desk.dragging && isSel
            x: p[0]; y: p[1]
            width: desk.cellW; height: desk.cellH
            z: held ? 10 : 1
            Behavior on x { enabled: !desk.dragging; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !desk.dragging; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            property real t: 0
            Component.onCompleted: t = 1
            Behavior on t { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
            opacity: Math.min(1, t) * desk.boot
            scale: (0.6 + 0.4 * t) * (held ? 1.06 : 1)

            Rectangle {
                anchors.fill: parent; anchors.margins: 2
                radius: 10
                color: ic.isSel ? "#330a84ff" : "#ffffff"
                opacity: ic.isSel ? 1 : (im.containsMouse ? 0.10 : 0)
                border.color: ic.isSel ? "#664da3ff" : "transparent"
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            AppIcon {
                id: icon
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6; size: Theme.deskIcon
                icon: desk.iconFor(ic.modelData)
                label: ic.modelData.name
            }
            Rectangle {
                anchors.horizontalCenter: lbl.horizontalCenter
                y: lbl.y - 1; width: lbl.paintedWidth + 10; height: lbl.paintedHeight + 2; radius: 5
                color: Theme.blue; visible: ic.isSel
            }
            Text {
                id: lbl
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: icon.bottom; anchors.topMargin: 4
                width: parent.width - 6
                horizontalAlignment: Text.AlignHCenter
                text: ic.modelData.type === "app" ? ic.modelData.name : ic.modelData.file
                color: "white"
                font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                style: ic.isSel ? Text.Normal : Text.Raised; styleColor: "#cc000000"
            }

            MouseArea {
                id: im
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point start
                property var origin: ({})
                property bool moved: false
                onPressed: m => {
                    if (m.button === Qt.RightButton) return
                    if (!ic.isSel) desk.select([ic.modelData.file], m.modifiers & Qt.ControlModifier)
                    const g = mapToItem(null, m.x, m.y); start = Qt.point(g.x, g.y); moved = false
                    let o = {}
                    for (let i = 0; i < icons.count; i++) {
                        const it = icons.itemAt(i)
                        if (it && desk.selected(it.modelData.file)) o[it.modelData.file] = [it.x, it.y]
                    }
                    origin = o
                }
                onPositionChanged: m => {
                    if (!pressed || m.buttons !== Qt.LeftButton) return
                    const g = mapToItem(null, m.x, m.y), dx = g.x - start.x, dy = g.y - start.y
                    if (!moved && Math.abs(dx) + Math.abs(dy) < 6) return
                    moved = true; desk.dragging = true
                    let l = {}
                    for (const f in origin) l[f] = [origin[f][0] + dx, origin[f][1] + dy]
                    desk.live = l
                }
                onReleased: m => {
                    if (!moved) return
                    let p = Object.assign({}, Os.deskPos)
                    for (const f in desk.live) p[f] = [Math.round(Math.max(0, Math.min(desk.width - desk.cellW, desk.live[f][0]))), Math.round(Math.max(32, Math.min(desk.height - desk.cellH - 80, desk.live[f][1])))]
                    Os.deskPos = p; Os.saveDeskPos()
                    desk.live = ({}); desk.dragging = false
                }
                onDoubleClicked: m => { if (m.button === Qt.LeftButton) Os.openDeskItem(ic.modelData) }
                onClicked: m => {
                    if (m.button !== Qt.RightButton) return
                    if (!ic.isSel) desk.select([ic.modelData.file], false)
                    const files = desk.selectedFiles(), one = files.length === 1, it = ic.modelData
                    const g = mapToItem(null, m.x, m.y)
                    let items = [{ text: "Открыть", action: "open" }]
                    if (one && it.type !== "app") items.push({ text: "Переименовать", action: "rename" })
                    if (one && it.type === "dir") items.push({ text: "Открыть в Файлах", action: "files" })
                    items.push({ sep: true })
                    items.push({ text: it.type === "app" && one ? "Удалить ярлык с рабочего стола" : (files.length > 1 ? "Удалить (" + files.length + ")" : "Переместить в корзину"), action: "del", danger: true })
                    Os.showMenu(g.x, g.y, items, act => {
                        if (act === "open") { for (const d of Os.deskItems) if (files.indexOf(d.file) !== -1) Os.openDeskItem(d) }
                        if (act === "files") Os.run(["ssabitov-run", "files", Os.deskDir + "/" + it.file])
                        if (act === "rename") Os.ask("Переименовать", "Новое имя для «" + it.file + "»:", it.file, "Готово", v => Os.renameDesk(it.file, v.trim()))
                        if (act === "del") { Os.deleteDeskItems(files); desk.sel = {} }
                    })
                }
            }
        }
    }
}
