// Панель инструментов: назад/вперёд, путь (как адресная строка Windows), вид, сортировка, поиск
import QtQuick

Rectangle {
    id: tb
    height: 52
    color: Theme.light ? "#eef0f3" : "#14171c"
    property alias search: sf
    signal sortMenu(real x, real y)
    signal newMenu(real x, real y)
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
    Row {
        id: nav; x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        IconBtn { icon: "chevron_left"; size: 22; disabled: Fm.backStack.length === 0; onClicked: Fm.goBack() }
        IconBtn { icon: "chevron_right"; size: 22; disabled: Fm.fwdStack.length === 0; onClicked: Fm.goForward() }
    }
    // строка пути: нажатие на пустое место — ввод пути вручную
    Rectangle {
        id: pathBox
        anchors.left: nav.right; anchors.leftMargin: 10; anchors.right: tools.left; anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        height: 34; radius: 17
        color: editing ? Theme.field : (pm.containsMouse ? Theme.hover : (Theme.light ? "#e1e4ea" : "#1f242c"))
        border.color: editing ? Theme.accent : "transparent"; border.width: 2
        property bool editing: false
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: { pathBox.editing = true; pin.text = (Fm.cwd === Fm.trash || Fm.cwd === Fm.computer) ? "" : Fm.cwd; pin.forceActiveFocus(); pin.selectAll() } }
        Flickable {
            id: crumbsF
            visible: !pathBox.editing
            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
            contentWidth: crumbs.width; clip: true; interactive: false
            contentX: Math.max(0, crumbs.width - width)
            Row {
                id: crumbs; height: parent.height; spacing: 0
                readonly property var parts: {
                    if (Fm.searchMode) return [{ t: "Результаты поиска «" + Fm.query + "»", p: "" }]
                    if (Fm.cwd === Fm.trash) return [{ t: "Корзина", p: Fm.trash, ic: "trash_can_outline" }]
                    if (Fm.cwd === Fm.computer) return [{ t: "Этот компьютер", p: Fm.computer, ic: "harddisk" }]
                    const out = []
                    let base = "", rest = Fm.cwd
                    if (Fm.cwd === Fm.home || Fm.cwd.indexOf(Fm.home + "/") === 0) { out.push({ t: "Домашняя", p: Fm.home, ic: "home_outline" }); base = Fm.home; rest = Fm.cwd.substring(Fm.home.length) }
                    else out.push({ t: "Компьютер", p: "/", ic: "harddisk" })
                    for (const s of rest.split("/").filter(x => x)) { base += "/" + s; out.push({ t: Fm.displayName(base), p: base }) }
                    return out
                }
                Repeater {
                    model: crumbs.parts
                    Row {
                        required property var modelData
                        required property int index
                        height: crumbs.height
                        Glyph { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; name: "chevron_right"; size: 14; color: Theme.faint; width: 16 }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 24; radius: 6; width: cr.width + 14
                            color: cm.containsMouse ? Theme.cardHi : "transparent"
                            Row {
                                id: cr; anchors.centerIn: parent; spacing: 5
                                Glyph { visible: !!modelData.ic; name: modelData.ic || ""; size: 14; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: modelData.t; color: index === crumbs.parts.length - 1 ? Theme.fg : Theme.dim; font.family: Theme.font; font.pixelSize: 13; font.weight: index === crumbs.parts.length - 1 ? Font.DemiBold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; enabled: modelData.p !== ""; onClicked: Fm.go(modelData.p) }
                        }
                    }
                }
            }
        }
        TextInput {
            id: pin
            visible: pathBox.editing
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: Theme.fg; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: 13
            onActiveFocusChanged: if (!activeFocus) pathBox.editing = false
            Keys.onEscapePressed: pathBox.editing = false
            Keys.onReturnPressed: {
                let t = text.trim(); if (t.indexOf("~") === 0) t = Fm.home + t.substring(1)
                App.qa('[ -d "$1" ] && realpath -- "$1"', [t], (o, c) => { if (c === 0 && o[0]) Fm.go(o[0]); else Fm.toast("Папка не найдена: " + t) })
                pathBox.editing = false
            }
        }
    }
    Row {
        id: tools; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
        Seg { model: ["", ""]; itemWidth: 34; current: Fm.view === "grid" ? 0 : 1; onPicked: i => Fm.view = i === 0 ? "grid" : "list"
            Glyph { x: 2 + 9; anchors.verticalCenter: parent.verticalCenter; name: "view_grid_outline"; size: 16; color: Theme.fg }
            Glyph { x: 2 + 34 + 9; anchors.verticalCenter: parent.verticalCenter; name: "format_list_bulleted"; size: 16; color: Theme.fg } }
        IconBtn { id: sortB; icon: "sort"; onClicked: { const p = mapToItem(tb, 0, height + 4); tb.sortMenu(p.x, p.y) } }
        IconBtn { id: newB; icon: "folder_plus_outline"; disabled: Fm.cwd === Fm.trash || Fm.searchMode; onClicked: { const p = mapToItem(tb, 0, height + 4); tb.newMenu(p.x, p.y) } }
        Item { width: 4; height: 1 }
        SrchField { id: sf; width: 190; placeholder: "Поиск"; onTextChanged: Fm.query = text }
    }
    Connections { target: Fm; function onCwdChanged() { if (sf.text !== "") sf.text = "" } }
}
