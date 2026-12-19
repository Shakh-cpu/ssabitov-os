// =====================================================================
//  Ssabitov — «Заметки»: список, поиск, закрепление, чек-листы, автосохранение
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Заметки"
        w0: 980; h0: 640
        bgColor: Theme.light ? "#f6f1e6" : "#1a1713"

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property var notes: []            // {id, text, pinned, created, modified}
            property string curId: ""
            property string query: ""
            readonly property var cur: notes.find(n => n.id === curId) || null
            Component.onCompleted: App.load("notes.json", null, l => {
                if (l === null) l = [{ id: "welcome", pinned: true, created: Date.now(), modified: Date.now(),
                    text: "Добро пожаловать в Заметки\nПервая строка — это заголовок заметки.\n\n☐ Нажмите на значок чек-листа, чтобы добавить задачу\n☑ Выполненные задачи отмечаются галочкой\n\nВсё сохраняется автоматически." }]
                root.notes = l
                if (l.length) root.curId = root.sorted.length ? root.sorted[0].id : ""
                if (App.arg !== "") App.query(["head", "-c", "200000", "--", App.arg], out => root.create(out.join("\n")))
            })
            readonly property var sorted: {
                const q = query.toLowerCase()
                return notes.filter(n => q === "" || n.text.toLowerCase().indexOf(q) !== -1)
                            .sort((a, b) => (b.pinned - a.pinned) || (b.modified - a.modified))
            }
            function titleOf(n) { const t = n.text.split("\n").find(l => l.trim() !== ""); return t ? t.replace(/^[☐☑]\s*/, "").substring(0, 80) : "Новая заметка" }
            function previewOf(n) { const ls = n.text.split("\n").filter(l => l.trim() !== ""); return ls.length > 1 ? ls[1].substring(0, 120) : "Нет текста" }
            function dateOf(t) {
                const d = new Date(t), now = new Date()
                if (d.toDateString() === now.toDateString()) return App.pad(d.getHours()) + ":" + App.pad(d.getMinutes())
                const y = new Date(now); y.setDate(now.getDate() - 1)
                if (d.toDateString() === y.toDateString()) return "Вчера"
                return d.toLocaleDateString(Qt.locale("ru_RU"), d.getFullYear() === now.getFullYear() ? "d MMMM" : "dd.MM.yyyy")
            }
            function create(text) {
                const n = { id: String(Date.now()) + Math.floor(Math.random() * 1000), text: text || "", pinned: false, created: Date.now(), modified: Date.now() }
                notes = [n].concat(notes); curId = n.id; save()
                Qt.callLater(() => { ed.forceActiveFocus(); ed.cursorPosition = ed.length })
            }
            function update(id, patch) { notes = notes.map(n => n.id === id ? Object.assign({}, n, patch) : n); saveT.restart() }
            function remove(id) {
                const i = sorted.findIndex(n => n.id === id)
                notes = notes.filter(n => n.id !== id); save()
                const s = sorted; curId = s.length ? s[Math.min(i, s.length - 1)].id : ""
            }
            function save() { App.save("notes.json", notes) }
            Timer { id: saveT; interval: 500; onTriggered: root.save() }

            // ---------- список ----------
            Rectangle {
                id: list
                width: Math.round(Math.max(200, Math.min(300, root.width * 0.3))); height: parent.height; color: Theme.light ? "#ece5d5" : "#221e18"
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.sep }
                Row {
                    x: 12; y: 12; spacing: 8
                    SrchField { width: 236; placeholder: "Поиск"; onTextChanged: root.query = text }
                    IconBtn { icon: "pencil_outline"; size: 18; onClicked: root.create("") }
                }
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: lv
                    anchors.fill: parent; anchors.topMargin: 52; anchors.leftMargin: 8; anchors.rightMargin: 8
                    clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                    model: root.sorted
                    section.property: "pinned"
                    section.delegate: Text { required property bool section; leftPadding: 8; topPadding: 10; bottomPadding: 4; text: section ? "Закреплённые" : "Заметки"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal } NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.spring; easing.type: Easing.OutBack } }
                    displaced: Transition { NumberAnimation { properties: "y"; duration: Theme.normal; easing.type: Easing.OutCubic } }
                    delegate: Rectangle {
                        id: it
                        required property var modelData
                        readonly property bool sel: root.curId === modelData.id
                        width: lv.width; height: 64; radius: 14
                        color: sel ? (Theme.light ? "#fffaf0" : "#2e281d") : (im.containsMouse ? Theme.hover : "transparent")
                        border.width: sel ? 1 : 0; border.color: "#d9a441"
                        Rectangle { visible: it.sel; x: 0; y: 14; width: 4; height: parent.height - 28; radius: 2; color: "#e8b04a" }
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Column {
                            x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24; spacing: 2
                            Row { spacing: 5; width: parent.width
                                Glyph { visible: it.modelData.pinned; name: "pin"; size: 12; color: Theme.orange; anchors.verticalCenter: parent.verticalCenter }
                                Text { width: parent.width - 20; text: root.titleOf(it.modelData); elide: Text.ElideRight; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold } }
                            Row { spacing: 8; width: parent.width
                                Text { text: root.dateOf(it.modelData.modified); color: it.sel ? Theme.fg : Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
                                Text { width: parent.width - 70; text: root.previewOf(it.modelData); elide: Text.ElideRight; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 } }
                        }
                        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { root.curId = it.modelData.id; if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [
                                { text: it.modelData.pinned ? "Открепить" : "Закрепить", icon: "pin_outline", action: () => root.update(it.modelData.id, { pinned: !it.modelData.pinned }) },
                                { text: "Скопировать текст", icon: "content_copy", action: () => App.run(["wl-copy", "--", it.modelData.text]) },
                                { sep: true },
                                { text: "Удалить", icon: "trash_can_outline", danger: true, action: () => root.askDelete(it.modelData) }]) } } }
                    }
                }
                Text { anchors.centerIn: parent; visible: root.sorted.length === 0; text: root.query ? "Ничего не найдено" : "Нет заметок"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
            }

            // ---------- редактор ----------
            Item {
                id: editor
                anchors.left: list.right; anchors.right: parent.right; height: parent.height
                Rectangle {
                    id: etb; width: parent.width; height: 48; color: "transparent"
                    Text { visible: parent.width > 460; anchors.centerIn: parent; text: root.cur ? root.cur.text.length + " символов · " + new Date(root.cur.modified).toLocaleString(Qt.locale("ru_RU"), "d MMMM yyyy, HH:mm") : ""; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        IconBtn { icon: "format_list_checks"; disabled: !root.cur; onClicked: root.toggleCheck() }
                        IconBtn { icon: root.cur && root.cur.pinned ? "pin" : "pin_outline"; active: root.cur && root.cur.pinned; disabled: !root.cur; onClicked: root.update(root.curId, { pinned: !root.cur.pinned }) }
                        IconBtn { icon: "trash_can_outline"; disabled: !root.cur; onClicked: root.askDelete(root.cur) }
                    }
                }
                Flickable {
                    ScrollBar.vertical: ThinBar {}
                    id: ef
                    anchors.top: etb.bottom; anchors.bottom: parent.bottom; width: parent.width
                    contentHeight: ed.height + 60; clip: true; boundsBehavior: Flickable.StopAtBounds
                    visible: root.cur !== null
                    function ensureVisible(r) { if (contentY >= r.y) contentY = r.y; else if (contentY + height <= r.y + r.height + 20) contentY = r.y + r.height + 20 - height }
                    TextEdit {
                        id: ed
                        objectName: "noteEditor"
                        x: Math.max(44, (ef.width - 680) / 2); width: Math.min(680, ef.width - 88)
                        height: Math.max(implicitHeight, ef.height - 40)
                        wrapMode: TextEdit.Wrap; selectByMouse: true; persistentSelection: true
                        color: Theme.fg; selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                        font.family: "Noto Serif"; font.pixelSize: 18
                        textFormat: TextEdit.PlainText
                        property string loadedId: ""
                        onCursorRectangleChanged: ef.ensureVisible(cursorRectangle)
                        onTextChanged: { if (loadedId === "" || loadedId !== root.curId) return; const n = root.notes.find(x => x.id === loadedId); if (n && text !== n.text) root.update(loadedId, { text: text, modified: Date.now() }) }
                        Connections { target: root; function onCurIdChanged() { ed.load() } }
                        Component.onCompleted: load()
                        function load() { const n = root.notes.find(x => x.id === root.curId); loadedId = ""; text = n ? n.text : ""; loadedId = root.curId; fade.restart() }
                        NumberAnimation { id: fade; target: ed; property: "opacity"; from: 0; to: 1; duration: Theme.normal }
                        // клик по ☐/☑ — отметить задачу
                        MouseArea {
                            anchors.fill: parent; acceptedButtons: Qt.LeftButton; propagateComposedEvents: true; cursorShape: Qt.IBeamCursor
                            onPressed: m => {
                                const pos = ed.positionAt(m.x, m.y), ch = ed.getText(pos, pos + 1), ch0 = ed.getText(Math.max(0, pos - 1), pos)
                                const at = ch === "☐" || ch === "☑" ? pos : (ch0 === "☐" || ch0 === "☑" ? pos - 1 : -1)
                                if (at >= 0 && m.x < ed.positionToRectangle(at).x + 22) { const c = ed.getText(at, at + 1); ed.remove(at, at + 1); ed.insert(at, c === "☐" ? "☑" : "☐"); m.accepted = true; return }
                                m.accepted = false
                            }
                        }
                        Keys.onReturnPressed: e => {
                            // в чек-листе Enter создаёт новую задачу
                            const ls = ed.text.lastIndexOf("\n", ed.cursorPosition - 1) + 1, line = ed.text.substring(ls, ed.cursorPosition)
                            if (/^[☐☑] ?$/.test(line)) { ed.remove(ls, ed.cursorPosition); return }
                            if (/^[☐☑] /.test(line)) { ed.insert(ed.cursorPosition, "\n☐ "); return }
                            e.accepted = false
                        }
                    }
                    // заголовок — первая строка крупнее (подсветка поверх)
                }
                Column {
                    anchors.centerIn: parent; spacing: 10; visible: root.cur === null
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "note_text_outline"; size: 60; color: Theme.faint }
                    Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Новая заметка"; primary: true; onClicked: root.create("") }
                }
            }
            function toggleCheck() {
                const p = ed.cursorPosition, ls = ed.text.lastIndexOf("\n", p - 1) + 1, c = ed.getText(ls, ls + 2)
                if (c === "☐ ") { ed.remove(ls, ls + 1); ed.insert(ls, "☑") }
                else if (c === "☑ ") ed.remove(ls, ls + 2)
                else ed.insert(ls, "☐ ")
                ed.forceActiveFocus()
            }
            function askDelete(n) { if (n) sheet.ask("Удалить заметку «" + titleOf(n) + "»?", "Её нельзя будет восстановить.", "Удалить", true, false, "", () => root.remove(n.id)) }
            Keys.onPressed: e => {
                if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_N) { create(""); e.accepted = true }
                else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_L) { toggleCheck(); e.accepted = true }
            }
            Shortcut { sequence: "Ctrl+N"; onActivated: root.create("") }
            Shortcut { sequence: "Ctrl+L"; onActivated: root.toggleCheck() }
            Sheet { id: sheet }
            PopMenu { id: menu }
        }
    }
}
