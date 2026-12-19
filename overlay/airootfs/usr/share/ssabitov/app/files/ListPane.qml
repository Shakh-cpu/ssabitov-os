// Список с колонками: имя, дата, размер, тип
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: pane
    property Item root
    property string dropPath: ""
    property bool animateIn: false
    readonly property int cols: 1
    signal itemMenu(var it, real x, real y)
    signal bgMenu(real x, real y)
    readonly property bool trash: Fm.cwd === Fm.trash
    readonly property real wDate: 170
    readonly property real wSize: 90
    readonly property real wKind: 150
    function pathAt(x, y) {
        const p = lv.mapFromItem(pane, x, y)
        const i = lv.indexAt(p.x, p.y + lv.contentY)
        return i >= 0 ? Fm.shown[i] : null
    }
    function ensureVisible(i) { lv.positionViewAtIndex(i, ListView.Contain) }

    Rectangle {
        id: hdr; width: parent.width; height: 28; color: Theme.window; z: 2
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
        component Col: Item {
            property string label; property string key; property real w
            width: w; height: hdr.height
            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: parent.label; color: Fm.sortKey === parent.key ? Theme.fg : Theme.dim; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
            Glyph { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; visible: Fm.sortKey === parent.key; name: Fm.sortAsc ? "chevron_up" : "chevron_down"; size: 13; color: Theme.dim }
            Rectangle { anchors.left: parent.left; height: 14; width: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.sep; visible: parent.x > 0 }
            MouseArea { anchors.fill: parent; onClicked: Fm.setSort(parent.key) }
        }
        Row {
            x: 12
            Col { label: "Имя"; key: "name"; w: pane.width - 24 - pane.wDate - pane.wSize - pane.wKind }
            Col { label: pane.trash ? "Удалено" : (Fm.searchMode ? "Изменено" : "Дата изменения"); key: "mtime"; w: pane.wDate }
            Col { label: "Размер"; key: "size"; w: pane.wSize }
            Col { label: pane.trash ? "Откуда" : "Тип"; key: "kind"; w: pane.wKind }
        }
    }
    MouseArea {
        anchors.fill: lv
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: m => { pane.forceActiveFocus(); Fm.clearSel(); if (m.button === Qt.RightButton) { const p = mapToItem(pane.root, m.x, m.y); pane.bgMenu(p.x, p.y) } }
        onWheel: w => lv.contentY = Math.max(0, Math.min(lv.contentHeight - lv.height, lv.contentY - w.angleDelta.y * 0.9))
    }
    ListView {
        ScrollBar.vertical: ThinBar {}
        id: lv
        anchors.top: hdr.bottom; anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.topMargin: 4
        interactive: false; clip: true
        model: Fm.shown
        Behavior on contentY { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        delegate: Rectangle {
            id: d
            required property var modelData
            required property int index
            readonly property bool selected: Fm.isSel(modelData.path)
            width: lv.width; height: 28; radius: 6
            color: pane.dropPath === modelData.path ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : selected ? Theme.accent : (index % 2 ? (Theme.light ? "#08000000" : "#08ffffff") : "transparent")
            opacity: Fm.clipCut && Fm.clipboard.indexOf(modelData.path) !== -1 ? 0.45 : 1
            Component.onCompleted: if (pane.animateIn && index < 40) { opacity = 0; x = -10; ap.start() }
            ParallelAnimation { id: ap
                SequentialAnimation { PauseAnimation { duration: Math.min(d.index * 10, 240) } NumberAnimation { target: d; property: "opacity"; to: 1; duration: Theme.normal } }
                SequentialAnimation { PauseAnimation { duration: Math.min(d.index * 10, 240) } NumberAnimation { target: d; property: "x"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic } } }
            readonly property color ink: selected ? "white" : Theme.fg
            readonly property color ink2: selected ? "#e6ffffff" : Theme.dim
            Row {
                x: 4; height: parent.height
                Item {
                    width: pane.width - 24 - pane.wDate - pane.wSize - pane.wKind; height: parent.height
                    FileIcon { x: 4; anchors.verticalCenter: parent.verticalCenter; item: d.modelData; size: 20 }
                    Text { x: 32; width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; text: d.modelData.name + (d.modelData.where ? "   —  " + d.modelData.where.replace(Fm.home, "~") : ""); elide: Text.ElideMiddle; color: d.ink; font.family: Theme.font; font.pixelSize: 13 }
                }
                Text { width: pane.wDate; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: Fm.dateText(d.modelData.mtime); elide: Text.ElideRight; color: d.ink2; font.family: Theme.font; font.pixelSize: 12 }
                Text { width: pane.wSize; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: d.modelData.dir ? "—" : App.humanSize(d.modelData.size); color: d.ink2; font.family: Theme.font; font.pixelSize: 12 }
                Text { width: pane.wKind; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: pane.trash ? d.modelData.orig.replace(Fm.home, "~") : d.modelData.kind; elide: Text.ElideMiddle; color: d.ink2; font.family: Theme.font; font.pixelSize: 12 }
            }
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point p0; property bool moved: false
                onPressed: m => {
                    pane.forceActiveFocus(); moved = false; p0 = Qt.point(m.x, m.y)
                    if (m.button === Qt.RightButton) { if (!d.selected) Fm.selectOnly(d.modelData.path); const p = mapToItem(pane.root, m.x, m.y); pane.itemMenu(d.modelData, p.x, p.y); return }
                    if (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier) || !d.selected) Fm.select(d.modelData.path, m.modifiers)
                }
                onPositionChanged: m => {
                    if (!pressed || !(pressedButtons & Qt.LeftButton)) return
                    const p = mapToItem(pane.root, m.x, m.y)
                    if (!moved && Math.hypot(m.x - p0.x, m.y - p0.y) > 8) { moved = true; pane.root.dragStart(d.modelData) }
                    if (moved) pane.root.dragMove(p.x, p.y)
                }
                onReleased: m => {
                    if (moved) { const p = mapToItem(pane.root, m.x, m.y); pane.root.dragEnd(p.x, p.y, m.modifiers); return }
                    if (m.button === Qt.LeftButton && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) Fm.selectOnly(d.modelData.path)
                }
                onDoubleClicked: m => { if (m.button === Qt.LeftButton) Fm.open(d.modelData) }
            }
        }
    }
    Text { anchors.centerIn: parent; visible: Fm.shown.length === 0 && !Fm.loading && !Fm.searching; text: Fm.searchMode ? "Ничего не найдено" : (pane.trash ? "Корзина пуста" : "Папка пуста"); color: Theme.faint; font.family: Theme.font; font.pixelSize: 15 }
}
