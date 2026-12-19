// Значки: выделение рамкой, перетаскивание, плавное появление
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: pane
    property Item root
    property string dropPath: ""
    property bool animateIn: false
    readonly property int cols: Math.max(1, Math.floor(grid.width / grid.cellWidth))
    signal itemMenu(var it, real x, real y)
    signal bgMenu(real x, real y)
    function pathAt(x, y) {
        const p = grid.mapFromItem(pane, x, y)
        const i = grid.indexAt(p.x + grid.contentX, p.y + grid.contentY)
        return i >= 0 ? Fm.shown[i] : null
    }
    function ensureVisible(i) { grid.positionViewAtIndex(i, GridView.Contain) }

    // фон: клик — снять выделение, рамка — выделить, колесо — прокрутка
    MouseArea {
        id: bg
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point a
        property bool band: false
        onPressed: m => {
            pane.forceActiveFocus()
            if (m.button === Qt.RightButton) { Fm.clearSel(); const p = mapToItem(pane.root, m.x, m.y); pane.bgMenu(p.x, p.y); return }
            a = Qt.point(m.x, m.y + grid.contentY); band = true
            if (!(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) Fm.clearSel()
            rb.update(m.x, m.y)
        }
        onPositionChanged: m => { if (band) rb.update(m.x, m.y) }
        onReleased: band = false
        onWheel: w => { grid.contentY = Math.max(0, Math.min(grid.contentHeight - grid.height, grid.contentY - w.angleDelta.y * 0.9)); }
    }
    Rectangle {
        id: rb
        visible: bg.band && width > 3 && height > 3
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18); border.color: Theme.accent; radius: 3
        function update(mx, my) {
            const by = my + grid.contentY
            const x0 = Math.min(bg.a.x, mx), x1 = Math.max(bg.a.x, mx), y0 = Math.min(bg.a.y, by), y1 = Math.max(bg.a.y, by)
            x = x0; y = y0 - grid.contentY; width = x1 - x0; height = y1 - y0
            if (width < 3 && height < 3) return
            const cw = grid.cellWidth, ch = grid.cellHeight, list = Fm.shown, out = []
            const gx = grid.x, gy = grid.y
            for (let i = 0; i < list.length; i++) {
                const cx = gx + (i % pane.cols) * cw, cy = gy + Math.floor(i / pane.cols) * ch
                if (cx + cw * 0.8 > x0 && cx + cw * 0.2 < x1 && cy + ch * 0.8 > y0 && cy + ch * 0.1 < y1) out.push(list[i].path)
            }
            Fm.setSel(out)
        }
    }
    GridView {
        ScrollBar.vertical: ThinBar {}
        id: grid
        anchors.fill: parent; anchors.margins: 12
        interactive: false; clip: true
        cellWidth: Math.max(96, Fm.iconSize + 44); cellHeight: Fm.iconSize + 58
        model: Fm.shown
        Behavior on contentY { enabled: !bg.band; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        delegate: Item {
            id: d
            required property var modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            readonly property bool selected: Fm.isSel(modelData.path)
            readonly property bool target: pane.dropPath === modelData.path
            opacity: Fm.clipCut && Fm.clipboard.indexOf(modelData.path) !== -1 ? 0.45 : 1
            Item {
                id: inner; anchors.fill: parent
                Component.onCompleted: if (pane.animateIn && d.index < 80) { opacity = 0; scale = 0.9; appear.start() }
                ParallelAnimation {
                    id: appear
                    PauseAnimation { duration: Math.min(d.index * 9, 260) }
                    NumberAnimation { target: inner; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
                    NumberAnimation { target: inner; property: "scale"; to: 1; duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 2
                    width: Fm.iconSize + 18; height: Fm.iconSize + 14; radius: 9
                    color: d.target ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : d.selected ? (Theme.light ? "#1e000000" : "#30ffffff") : (ma.containsMouse ? Theme.card : "transparent")
                    border.color: d.target ? Theme.accent : "transparent"; border.width: 2
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }
                FileIcon { id: icn; anchors.horizontalCenter: parent.horizontalCenter; y: 9; item: d.modelData; size: Fm.iconSize
                    scale: ma.pressed ? 0.94 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } } }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.top: icn.bottom; anchors.topMargin: 8
                    width: Math.min(nm.implicitWidth, grid.cellWidth - 8) + 10; height: nm.height + 4; radius: 5
                    color: d.selected ? Theme.accent : "transparent"
                    Text {
                        id: nm; anchors.centerIn: parent; width: Math.min(implicitWidth, grid.cellWidth - 8)
                        text: d.modelData.name; horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: d.selected ? 4 : 2; elide: Text.ElideMiddle
                        color: d.selected ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12
                    }
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent; anchors.margins: 3
                hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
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
    Column {
        anchors.centerIn: parent; spacing: 8
        visible: Fm.shown.length === 0 && !Fm.loading && !Fm.searching
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: Fm.searchMode ? "magnify_close" : (Fm.cwd === Fm.trash ? "trash_can_outline" : "folder_open_outline"); size: 54; color: Theme.faint }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Fm.error !== "" ? Fm.error : Fm.searchMode ? "Ничего не найдено" : (Fm.cwd === Fm.trash ? "Корзина пуста" : "Папка пуста"); color: Theme.faint; font.family: Theme.font; font.pixelSize: 15 }
    }
}
