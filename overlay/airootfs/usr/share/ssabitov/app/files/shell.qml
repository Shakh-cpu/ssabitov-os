// =====================================================================
//  Ssabitov — «Файлы»
// =====================================================================
import Quickshell
import QtQuick

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Файлы"
        w0: 1060; h0: 680
        bgColor: Theme.light ? "#eef0f3" : "#14171c"
        cornerRad: 18

        Item {
            id: root
            anchors.fill: parent
            focus: true

            // ---------- перетаскивание ----------
            property var dragItems: []
            property bool dragging: false
            function dragStart(it) { dragItems = Fm.isSel(it.path) ? Fm.selected : [it]; dragging = true; ghost.x = -999 }
            function targetAt(x, y) {
                if (x < side.width) { const p = side.pathAt(x, y); return p }
                const it = pane.item ? pane.item.pathAt(x - pane.x, y - pane.y) : null
                if (it && it.dir && dragItems.every(d => d.path !== it.path)) return it.path
                return ""
            }
            function dragMove(x, y) { ghost.x = x + 10; ghost.y = y + 6; const t = targetAt(x, y); side.dropPath = t; if (pane.item) pane.item.dropPath = t }
            function dragEnd(x, y, mods) {
                const t = targetAt(x, y)
                dragging = false; side.dropPath = ""; if (pane.item) pane.item.dropPath = ""
                if (t !== "") Fm.moveTo(dragItems.map(i => i.path), t, mods & Qt.ControlModifier)
            }

            Sidebar {
                id: side
                width: 210; height: parent.height
                onMenuFor: (path, x, y) => {
                    if (path === Fm.trash) menu.popup(x, y, [{ text: "Очистить корзину", icon: "delete_forever_outline", danger: true, action: () => root.askEmpty() }])
                    else menu.popup(x, y, [{ text: "Открыть", icon: "folder_open_outline", action: () => Fm.go(path) }, { text: "Открыть в терминале", icon: "console", action: () => App.portal("terminal", path) }])
                }
            }
            Toolbar {
                id: tbar
                anchors.left: side.right; anchors.right: parent.right
                onSortMenu: (x, y) => menu.popup(x - 150, y, root.sortItems())
                onNewMenu: (x, y) => menu.popup(x - 150, y, [
                    { text: "Новая папка", icon: "folder_plus_outline", key: "Ctrl+Shift+N", action: () => root.newFolder() },
                    { text: "Новый текстовый файл", icon: "text_box_outline", action: () => Fm.newFile(n => root.askRename(Fm.cwd + "/" + n)) }])
            }
            // панель действий корзины
            Rectangle {
                id: trashBar
                anchors.left: side.right; anchors.right: parent.right; anchors.top: tbar.bottom
                height: Fm.cwd === Fm.trash && Fm.items.length > 0 ? 40 : 0; clip: true
                color: Theme.light ? "#f0f0f3" : "#22232a"
                Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "Объекты в корзине можно восстановить или удалить навсегда"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Btn { text: "Восстановить"; disabled: Fm.selCount === 0; onClicked: Fm.restore(Fm.selected) }
                    Btn { text: "Очистить корзину"; danger: true; onClicked: root.askEmpty() }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
            }
            Loader {
                id: pane
                anchors.left: side.right; anchors.right: parent.right; anchors.top: trashBar.bottom; anchors.bottom: status.top
                visible: Fm.cwd !== Fm.computer
                property bool animateIn: true
                sourceComponent: Fm.view === "grid" ? gridC : listC
                onLoaded: { item.root = root; item.animateIn = Qt.binding(() => pane.animateIn) }
                Component { id: gridC; GridPane { onItemMenu: (it, x, y) => root.itemMenu(it, x, y); onBgMenu: (x, y) => root.bgMenu(x, y) } }
                Component { id: listC; ListPane { onItemMenu: (it, x, y) => root.itemMenu(it, x, y); onBgMenu: (x, y) => root.bgMenu(x, y) } }
                opacity: 1
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            DisksPane {
                id: disksPane
                anchors.left: side.right; anchors.right: parent.right; anchors.top: trashBar.bottom; anchors.bottom: status.top
                visible: Fm.cwd === Fm.computer
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
            }
            Timer { id: animOff; interval: 700; onTriggered: pane.animateIn = false }
            Connections {
                target: Fm
                function onCwdChanged() { pane.animateIn = true; animOff.restart() }
                function onViewChanged() { pane.animateIn = true; animOff.restart() }
                function onToast(t) { toast.show(t) }
            }
            Component.onCompleted: animOff.start()

            // строка состояния
            Rectangle {
                id: status
                anchors.left: side.right; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 28; color: Theme.toolbar
                Rectangle { width: parent.width; height: 1; color: Theme.sep }
                Row {
                    x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const n = Fm.shown.length
                            let s = n + " " + (n % 10 === 1 && n % 100 !== 11 ? "объект" : (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20) ? "объекта" : "объектов"))
                            if (Fm.selCount > 0) { const sz = Fm.selected.filter(i => !i.dir).reduce((a, i) => a + i.size, 0); s += ", выбрано " + Fm.selCount + (sz > 0 ? " (" + App.humanSize(sz) + ")" : "") }
                            if (Fm.free > 0 && Fm.cwd !== Fm.trash) s += "  ·  свободно " + App.humanSize(Fm.free)
                            return s
                        }
                        color: Theme.dim; font.family: Theme.font; font.pixelSize: 11
                    }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Text { visible: Fm.busy || Fm.searching; anchors.verticalCenter: parent.verticalCenter; text: Fm.searching ? "Поиск…" : Fm.busyText; color: Theme.accent; font.family: Theme.font; font.pixelSize: 11 }
                    Glyph { visible: Fm.busy || Fm.searching; name: "refresh"; size: 13; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter
                        RotationAnimation on rotation { running: Fm.busy || Fm.searching; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
                    // размер значков
                    Glyph { visible: Fm.view === "grid"; name: "image_outline"; size: 12; color: Theme.faint; anchors.verticalCenter: parent.verticalCenter }
                    MiniSlider { visible: Fm.view === "grid"; width: 90; anchors.verticalCenter: parent.verticalCenter; value: (Fm.iconSize - 40) / 72; onMoved: v => { Fm.iconSize = Math.round(40 + v * 72); Fm.savePrefs() } }
                }
            }

            // призрак перетаскивания
            Rectangle {
                id: ghost
                visible: root.dragging
                width: 64; height: 64; radius: 12; color: "transparent"; z: 950
                FileIcon { anchors.centerIn: parent; item: root.dragItems[0] || {}; size: 52; opacity: 0.85 }
                Rectangle { visible: root.dragItems.length > 1; anchors.right: parent.right; anchors.top: parent.top; width: 22; height: 22; radius: 11; color: Theme.red
                    Text { anchors.centerIn: parent; text: root.dragItems.length; color: "white"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold } }
            }

            QuickLook { id: ql }
            Info { id: info }
            Sheet { id: sheet }
            PopMenu { id: menu }
            // всплывающая подсказка снизу
            Rectangle {
                id: toast
                property string text: ""
                anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: side.width / 2
                y: shownT ? parent.height - 74 : parent.height
                width: tt.width + 30; height: 34; radius: 17; z: 990
                color: Theme.light ? "#ee1d1d1f" : "#eef2f2f7"
                property bool shownT: false
                opacity: shownT ? 1 : 0
                Behavior on y { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Text { id: tt; anchors.centerIn: parent; text: toast.text; color: Theme.light ? "white" : "#1d1d1f"; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium }
                function show(t) { text = t; shownT = true; tHide.restart() }
                Timer { id: tHide; interval: 2200; onTriggered: toast.shownT = false }
            }

            // ---------- меню ----------
            function sortItems() {
                const k = Fm.sortKey, mark = x => k === x ? (Fm.sortAsc ? "↑" : "↓") : ""
                return [
                    { text: "По имени", icon: "sort_alphabetical_ascending", key: mark("name"), action: () => Fm.setSort("name") },
                    { text: "По дате изменения", icon: "sort_clock_ascending_outline", key: mark("mtime"), action: () => Fm.setSort("mtime") },
                    { text: "По размеру", icon: "sort", key: mark("size"), action: () => Fm.setSort("size") },
                    { text: "По типу", icon: "file_outline", key: mark("kind"), action: () => Fm.setSort("kind") },
                    { sep: true },
                    { text: Fm.showHidden ? "Скрыть скрытые файлы" : "Показать скрытые файлы", icon: Fm.showHidden ? "eye_off_outline" : "eye_outline", key: "Ctrl+H", action: () => Fm.showHidden = !Fm.showHidden }
                ]
            }
            function itemMenu(it, x, y) {
                if (Fm.cwd === Fm.trash) {
                    menu.popup(x, y, [
                        { text: "Восстановить", icon: "restore", action: () => Fm.restore(Fm.selected) },
                        { sep: true },
                        { text: "Удалить навсегда", icon: "delete_forever_outline", danger: true, action: () => root.askDeleteForever(true) }])
                    return
                }
                const many = Fm.selCount > 1
                const l = [{ text: "Открыть", icon: "open_in_new", key: "Enter", action: () => Fm.openSelected() }]
                if (!many && !it.dir) l.push({ text: "Быстрый просмотр", icon: "eye_outline", key: "Пробел", action: () => ql.show(it) })
                if (it.where) l.push({ text: "Показать в папке", icon: "folder_open_outline", action: () => { const p = it.path; Fm.go(it.where); Qt.callLater(() => Fm.selectOnly(p)) } })
                l.push({ sep: true })
                l.push({ text: "Копировать", icon: "content_copy", key: "Ctrl+C", action: () => Fm.copy() })
                l.push({ text: "Вырезать", icon: "content_cut", key: "Ctrl+X", action: () => Fm.cut() })
                if (it.dir && Fm.clipboard.length > 0) l.push({ text: "Вставить в папку", icon: "content_paste", action: () => Fm.paste(it.path) })
                l.push({ text: "Дублировать", icon: "content_copy", key: "Ctrl+D", action: () => Fm.duplicate() })
                if (!many) l.push({ text: "Переименовать", icon: "pencil_outline", key: "F2", action: () => root.askRename(it.path) })
                l.push({ sep: true })
                l.push({ text: many ? "Сжать объекты в ZIP" : "Сжать в ZIP", icon: "zip_box_outline", action: () => Fm.compress() })
                if (!many && Fm.archives.indexOf(it.ext) !== -1) l.push({ text: "Распаковать здесь", icon: "folder_open_outline", action: () => Fm.extract(it) })
                if (!many && Fm.isImage(it)) l.push({ text: "Сделать обоями", icon: "wallpaper", action: () => { App.portal("wallpaper", it.path); Fm.toast("Обои установлены") } })
                if (!many && it.dir) l.push({ text: "Открыть в терминале", icon: "console", action: () => App.portal("terminal", it.path) })
                l.push({ text: "Скопировать путь", icon: "content_copy", action: () => { App.run(["wl-copy", "--", Fm.selected.map(i => i.path).join("\n")]); Fm.toast("Путь скопирован") } })
                if (!many) l.push({ text: "Свойства", icon: "information_outline", key: "Alt+Enter", action: () => info.show(it) })
                l.push({ sep: true })
                l.push({ text: "Переместить в корзину", icon: "trash_can_outline", danger: true, key: "Delete", action: () => Fm.moveToTrash() })
                menu.popup(x, y, l)
            }
            function bgMenu(x, y) {
                if (Fm.cwd === Fm.trash) { if (Fm.items.length) menu.popup(x, y, [{ text: "Очистить корзину", icon: "delete_forever_outline", danger: true, action: () => root.askEmpty() }]); return }
                menu.popup(x, y, [
                    { text: "Новая папка", icon: "folder_plus_outline", key: "Ctrl+Shift+N", disabled: Fm.searchMode, action: () => root.newFolder() },
                    { text: "Новый текстовый файл", icon: "text_box_outline", disabled: Fm.searchMode, action: () => Fm.newFile(n => root.askRename(Fm.cwd + "/" + n)) },
                    { sep: true },
                    { text: Fm.clipboard.length > 1 ? "Вставить объекты (" + Fm.clipboard.length + ")" : "Вставить", icon: "content_paste", key: "Ctrl+V", disabled: Fm.clipboard.length === 0 || Fm.searchMode, action: () => Fm.paste() },
                    { text: "Выбрать всё", icon: "checkbox_marked_circle_outline", key: "Ctrl+A", action: () => Fm.selectAll() },
                    { sep: true },
                    { text: "Вид: " + (Fm.view === "grid" ? "список" : "значки"), icon: Fm.view === "grid" ? "format_list_bulleted" : "view_grid_outline", action: () => Fm.view = Fm.view === "grid" ? "list" : "grid" },
                    { text: Fm.showHidden ? "Скрыть скрытые файлы" : "Показать скрытые файлы", icon: "eye_outline", key: "Ctrl+H", action: () => Fm.showHidden = !Fm.showHidden },
                    { text: "Открыть в терминале", icon: "console", action: () => App.portal("terminal", Fm.cwd) },
                    { text: "Обновить", icon: "refresh", key: "F5", action: () => Fm.refresh() }])
            }
            function newFolder() { Fm.newFolder(n => root.askRename(Fm.cwd + "/" + n)) }
            function askRename(path) {
                // только что созданный объект ещё может не попасть в список — собираем описание сами
                const it = Fm.items.find(i => i.path === path) || Fm.shown.find(i => i.path === path)
                           || Fm.mk(path.substring(path.lastIndexOf("/") + 1), path, path.indexOf(".") === -1 || /\/Новая папка( \d+)?$/.test(path), 0, 0, "")
                sheet.ask("Переименовать", "", "Переименовать", false, true, it.name, v => Fm.rename(it, v))
                const dot = it.name.lastIndexOf(".")
                if (!it.dir && dot > 0) Qt.callLater(() => sheet.selectRange(0, dot))
            }
            function askDeleteForever(fromTrash) {
                const s = Fm.selected; if (s.length === 0) return
                sheet.ask(s.length === 1 ? "Удалить «" + s[0].name + "» навсегда?" : "Удалить навсегда объекты (" + s.length + ")?", "Это действие нельзя отменить.", "Удалить", true, false, "",
                          () => fromTrash ? Fm.trashDelete(s) : Fm.deleteForever(s.map(i => i.path)))
            }
            function askEmpty() { sheet.ask("Очистить корзину?", "Все объекты в корзине будут удалены навсегда.", "Очистить", true, false, "", () => Fm.emptyTrash()) }

            // ---------- клавиатура (как в Windows и macOS) ----------
            function moveSel(step) {
                const list = Fm.shown; if (list.length === 0) return
                let i = list.findIndex(x => x.path === Fm.anchor)
                i = i < 0 ? 0 : Math.max(0, Math.min(list.length - 1, i + step))
                Fm.selectOnly(list[i].path); if (pane.item) pane.item.ensureVisible(i)
                if (ql.shown) ql.show(list[i])
            }
            Keys.onPressed: e => {
                const ctrl = e.modifiers & Qt.ControlModifier, cols = pane.item ? pane.item.cols : 1
                if (sheet.shown || menu.shown) return
                if (ql.shown && (e.key === Qt.Key_Space || e.key === Qt.Key_Escape)) { ql.close(); e.accepted = true; return }
                if (e.key === Qt.Key_Space && Fm.selCount === 1) ql.show(Fm.selected[0])
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (e.modifiers & Qt.AltModifier && Fm.selCount === 1) info.show(Fm.selected[0]); else Fm.openSelected() }
                else if (e.key === Qt.Key_Backspace || (e.key === Qt.Key_Left && e.modifiers & Qt.AltModifier)) Fm.goBack()
                else if (e.key === Qt.Key_Right && e.modifiers & Qt.AltModifier) Fm.goForward()
                else if (e.key === Qt.Key_Up && e.modifiers & Qt.AltModifier) Fm.goUp()
                else if (e.key === Qt.Key_Left) moveSel(-1)
                else if (e.key === Qt.Key_Right) moveSel(1)
                else if (e.key === Qt.Key_Up) moveSel(-cols)
                else if (e.key === Qt.Key_Down) moveSel(cols)
                else if (e.key === Qt.Key_Delete) { if (e.modifiers & Qt.ShiftModifier || Fm.cwd === Fm.trash) askDeleteForever(Fm.cwd === Fm.trash); else Fm.moveToTrash() }
                else if (e.key === Qt.Key_F2 && Fm.selCount === 1) askRename(Fm.selected[0].path)
                else if (e.key === Qt.Key_F5) Fm.refresh()
                else if (ctrl && e.key === Qt.Key_A) Fm.selectAll()
                else if (ctrl && e.key === Qt.Key_C) Fm.copy()
                else if (ctrl && e.key === Qt.Key_X) Fm.cut()
                else if (ctrl && e.key === Qt.Key_V) Fm.paste()
                else if (ctrl && e.key === Qt.Key_D) Fm.duplicate()
                else if (ctrl && e.key === Qt.Key_H) Fm.showHidden = !Fm.showHidden
                else if (ctrl && e.key === Qt.Key_F) tbar.search.input.forceActiveFocus()
                else if (ctrl && e.key === Qt.Key_N && e.modifiers & Qt.ShiftModifier) newFolder()
                else if (ctrl && e.key === Qt.Key_1) Fm.view = "grid"
                else if (ctrl && e.key === Qt.Key_2) Fm.view = "list"
                else if (e.key === Qt.Key_Escape) Fm.clearSel()
                else return
                e.accepted = true
            }
        }
    }
}
