// Launchpad: свайп мышью, контекстное меню, перетаскивание ярлыка на рабочий стол
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: lp
    property real t: Os.panel === "launcher" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: t > 0.002
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "ssabitov-launchpad"
    WlrLayershell.keyboardFocus: Os.panel === "launcher" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    // ---------- данные ----------
    property string query: ""
    property int page: 0
    readonly property int cols: width < 1200 ? 5 : 6
    readonly property int rows: height < 760 ? 3 : 4
    readonly property int perPage: cols * rows
    readonly property var list: Os.allApps.filter(a => !a.hidden && (!a.liveOnly || Os.isLive) && a.name.toLowerCase().indexOf(query.toLowerCase()) !== -1)
    readonly property int pages: Math.max(1, Math.ceil(list.length / perPage))
    property real stag: 0                 // каскадное появление
    property var hovered: null
    property var menuApp: null

    // перетаскивание
    property var dragApp: null
    property bool peek: false             // показан рабочий стол
    property point dragPos
    property real peekT: peek ? 1 : 0
    Behavior on peekT { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

    // свайп
    property real swipe: 0
    property bool swiping: false

    NumberAnimation { id: stagAnim; target: lp; property: "stag"; from: 0; to: 2.2; duration: 950; easing.type: Easing.OutCubic }
    Connections {
        target: Os
        function onPanelChanged() {
            if (Os.panel === "launcher") { search.text = ""; lp.page = 0; lp.menuApp = null; lp.peek = false; lp.dragApp = null; stagAnim.restart(); search.forceActiveFocus() }
        }
    }
    onQueryChanged: { page = 0; stagAnim.restart() }
    function goPage(p) { page = Math.max(0, Math.min(pages - 1, p)); menuApp = null }
    function wheelPage(w) {
        if (wheelLock.running) return
        const d = Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y) ? w.angleDelta.x : w.angleDelta.y
        if (d < 0) goPage(page + 1); else if (d > 0) goPage(page - 1)
        wheelLock.start()
    }

    // ---------- фон ----------
    Item {
        anchors.fill: parent
        opacity: lp.t * (1 - lp.peekT)
        Image {
            anchors.fill: parent
            source: Os.wallStill !== "" ? "file://" + Os.wallStill : ""
            sourceSize: Qt.size(96, 54)          // маленькая копия = размытие почти без затрат
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.3 }
    }

    // подсказка при перетаскивании на рабочий стол
    Glass {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 60 + 10 * (1 - lp.peekT)
        width: hintTxt.width + 40; height: 42; radius: 21
        opacity: lp.peekT
        visible: opacity > 0.01
        Text { id: hintTxt; anchors.centerIn: parent; text: "Отпустите, чтобы положить ярлык на рабочий стол"; color: "white"; font.family: Theme.font; font.pixelSize: 13 }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: lp.t * (1 - lp.peekT)
        scale: (1.1 - 0.1 * lp.t) * (1 - 0.06 * lp.peekT)

        // ---------- поиск ----------
        Rectangle {
            id: searchBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: 50
            width: search.activeFocus && search.text !== "" ? 480 : 430
            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
            height: 40; radius: 20
            color: "#40000000"
            border.color: search.activeFocus ? "#a6ffffff" : "#59ffffff"; border.width: 1
            Behavior on border.color { ColorAnimation { duration: 200 } }
            Image { x: 16; anchors.verticalCenter: parent.verticalCenter; source: Theme.icon("search"); sourceSize: Qt.size(36, 36); width: 17; height: 17; opacity: 0.85 }
            TextInput {
                id: search
                x: 46; width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter
                color: "white"; font.family: Theme.font; font.pixelSize: 15
                selectionColor: Theme.blue; clip: true
                onTextChanged: lp.query = text
                Keys.onEscapePressed: { if (lp.menuApp) lp.menuApp = null; else if (text !== "") text = ""; else Os.close() }
                Keys.onReturnPressed: if (lp.list.length > 0) Os.launch(lp.list[0])
                Keys.onPressed: e => {
                    if (text === "" && e.key === Qt.Key_Right) { lp.goPage(lp.page + 1); e.accepted = true }
                    if (text === "" && e.key === Qt.Key_Left) { lp.goPage(lp.page - 1); e.accepted = true }
                    if (e.key === Qt.Key_PageDown) lp.goPage(lp.page + 1)
                    if (e.key === Qt.Key_PageUp) lp.goPage(lp.page - 1)
                }
            }
            Text { x: 46; anchors.verticalCenter: parent.verticalCenter; visible: search.text === ""; text: "Поиск приложений"; color: "#ccffffff"; font.family: Theme.font; font.pixelSize: 15 }
        }

        // ---------- страницы ----------
        Item {
            id: pagesView
            anchors.top: searchBox.bottom; anchors.topMargin: 38
            anchors.left: parent.left; anchors.right: parent.right
            height: lp.rows * 152
            clip: true

            Row {
                id: pagesRow
                property real target: -lp.page * pagesView.width
                x: target + lp.swipe
                Behavior on x { enabled: !lp.swiping; NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
                Repeater {
                    id: pageRep
                    model: lp.t > 0 ? lp.pages : 0
                    Item {
                        id: pg
                        required property int index
                        property alias grid: grid
                        width: pagesView.width; height: pagesView.height
                        Grid {
                            id: grid
                            anchors.horizontalCenter: parent.horizontalCenter
                            columns: lp.cols; columnSpacing: 54; rowSpacing: 18
                            Repeater {
                                model: lp.list.slice(pg.index * lp.perPage, (pg.index + 1) * lp.perPage)
                                Item {
                                    id: cell
                                    required property var modelData
                                    required property int index
                                    width: 124; height: 134
                                    readonly property real p: Theme.clamp01(lp.stag * 1.5 - index * 0.04)
                                    readonly property bool isHover: lp.hovered === cell && !lp.dragApp
                                    readonly property bool isDragged: lp.dragApp === modelData
                                    opacity: p * (isDragged ? 0.25 : 1)
                                    scale: (0.4 + 0.6 * Theme.backOut(p)) * (isHover ? (pager.pressed ? 0.9 : 1.08) : 1)
                                    Behavior on scale { enabled: cell.p >= 1; NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                                    AppIcon {
                                        id: ico
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        size: 100
                                        icon: cell.modelData.icon; logo: cell.modelData.logo === true; label: cell.modelData.name
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: ico.bottom; anchors.topMargin: 6
                                        text: cell.modelData.name; color: "white"
                                        font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold
                                        style: Text.Raised; styleColor: "#73000000"
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // вся мышь страниц — здесь: клик, свайп, перетаскивание, меню
            MouseArea {
                id: pager
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point start
                property var pressCell: null
                property real pressTime: 0
                property string mode: ""          // "" | swipe | drag
                property bool gestured: false     // был свайп/перетаскивание — клик не считать
                function cellAt(mx, my) {
                    const pg = pageRep.itemAt(lp.page)
                    if (!pg) return null
                    const pt = pager.mapToItem(pg.grid, mx, my)
                    const c = pg.grid.childAt(pt.x, pt.y)
                    return c && c.modelData ? c : null
                }
                onPositionChanged: m => {
                    if (!pressed) { lp.hovered = cellAt(m.x, m.y); return }
                    const dx = m.x - start.x, dy = m.y - start.y
                    if (mode === "") {
                        if (Math.abs(dx) < 8 && Math.abs(dy) < 8) return
                        // долгое нажатие на иконке + движение = перетаскивание, быстрое движение = листание
                        if (pressCell && Date.now() - pressTime > 280) { mode = "drag"; lp.dragApp = pressCell.modelData; peekTimer.restart() }
                        else { mode = "swipe"; lp.swiping = true }
                    }
                    if (mode === "swipe") {
                        let d = dx
                        if ((lp.page === 0 && d > 0) || (lp.page === lp.pages - 1 && d < 0)) d = d / 3   // сопротивление на краях
                        lp.swipe = d
                    }
                    if (mode === "drag") lp.dragPos = pager.mapToItem(null, m.x, m.y)
                }
                onPressed: m => {
                    lp.menuApp = null
                    start = Qt.point(m.x, m.y); mode = ""; gestured = false; pressTime = Date.now()
                    pressCell = cellAt(m.x, m.y)
                    lp.dragPos = pager.mapToItem(null, m.x, m.y)
                }
                onReleased: m => {
                    if (mode === "swipe") {
                        const dx = m.x - start.x, w = pagesView.width
                        lp.swiping = false; lp.swipe = 0
                        if (dx < -w * 0.14) lp.goPage(lp.page + 1)
                        else if (dx > w * 0.14) lp.goPage(lp.page - 1)
                    } else if (mode === "drag") {
                        peekTimer.stop()
                        if (lp.peek) {
                            const g = lp.dragPos
                            Os.addShortcut(lp.dragApp, g.x - 48, g.y - 40)
                            lp.dragApp = null; lp.peek = false
                            Os.close()
                        } else lp.dragApp = null
                    }
                    gestured = mode !== ""
                    mode = ""
                }
                onClicked: m => {
                    if (gestured) { gestured = false; return }
                    const c = cellAt(m.x, m.y)
                    if (m.button === Qt.RightButton) {
                        if (!c) return
                        const g = pager.mapToItem(content, m.x, m.y)
                        lp.menuApp = c.modelData; menu.x = Math.min(g.x, lp.width - menu.width - 10); menu.y = Math.min(g.y, lp.height - menu.height - 10)
                        return
                    }
                    if (c) Os.launch(c.modelData); else Os.close()
                }
                onExited: lp.hovered = null
                onWheel: w => lp.wheelPage(w)
            }
            Timer { id: wheelLock; interval: 380 }
            Timer { id: peekTimer; interval: 2000; onTriggered: if (lp.dragApp) lp.peek = true }
        }

        // пусто
        Text {
            anchors.centerIn: pagesView
            visible: lp.list.length === 0
            text: "Ничего не найдено"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 18
        }

        // точки страниц
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: pagesView.bottom; anchors.topMargin: 10
            spacing: 10
            visible: lp.pages > 1
            Repeater {
                model: lp.pages
                Rectangle {
                    required property int index
                    width: index === lp.page ? 22 : 8; height: 8; radius: 4
                    color: index === lp.page ? "white" : "#73ffffff"
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                    MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: lp.goPage(index) }
                }
            }
        }

        // клик мимо страниц — закрыть
        MouseArea {
            anchors.fill: parent; z: -1
            onClicked: { if (lp.menuApp) lp.menuApp = null; else Os.close() }
            onWheel: w => lp.wheelPage(w)
        }

        // контекстное меню приложения
        Glass {
            id: menu
            z: 50
            width: 250; height: mcol.height + 12; radius: 12
            property real t: lp.menuApp ? 1 : 0
            Behavior on t { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            visible: t > 0.01
            opacity: t
            scale: 0.92 + 0.08 * t
            transformOrigin: Item.TopLeft
            MouseArea { anchors.fill: parent }
            Column {
                id: mcol
                x: 6; y: 6; width: parent.width - 12
                MenuRow { text: "Открыть"; onClicked: { const a = lp.menuApp; lp.menuApp = null; Os.launch(a) } }
                MenuRow {
                    text: "Добавить на рабочий стол"
                    onClicked: {
                        const a = lp.menuApp; lp.menuApp = null
                        const n = Os.deskItems.length, rows = Math.max(1, Math.floor((lp.height - 140) / 104))
                        Os.addShortcut(a, lp.width - 112 - Math.floor(n / rows) * 96, 42 + (n % rows) * 104)
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.stroke }
                MenuRow {
                    text: lp.menuApp && Os.isInstalled(lp.menuApp) ? "Удалить приложение…" : "Удалить приложение (не установлено)"
                    danger: true
                    onClicked: { const a = lp.menuApp; lp.menuApp = null; Os.uninstall(a) }
                }
            }
        }
    }

    // «призрак» перетаскиваемой иконки
    AppIcon {
        visible: lp.dragApp !== null
        x: lp.dragPos.x - size / 2; y: lp.dragPos.y - size / 2
        size: 96 - 26 * lp.peekT
        icon: lp.dragApp ? lp.dragApp.icon : ""; logo: lp.dragApp ? lp.dragApp.logo === true : false
        label: lp.dragApp ? lp.dragApp.name : ""
        scale: 1.06
        z: 100
    }
}
