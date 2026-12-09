// =====================================================================
//  Окно приложения Ssabitov — в стиле macOS.
//   • слева три кнопки: красная — закрыть, жёлтая — свернуть, зелёная — растянуть окно
//     по рабочей области (шапка и панели остаются видны); с Alt — полный экран (как F11);
//   • название по центру, скруглённые углы, плавное появление и закрытие;
//   • за шапку окно перетаскивается левой кнопкой мыши, двойной клик — растянуть;
//   • за любой край и угол окно можно растягивать;
//   • в полноэкранном режиме шапка прячется и выезжает, если подвести мышь к верхнему краю.
//  Перетаскивание и растягивание выполняет сам композитор (startSystemMove /
//  startSystemResize), поэтому работает плавно и без нагрузки на процессор.
//  «Закрытие» окна быстрых приложений только прячет его (процесс остаётся в памяти),
//  и повторное открытие происходит мгновенно. Ctrl+Q завершает приложение по-настоящему.
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

FloatingWindow {
    id: w
    property string appTitle: ""
    property int w0: 900
    property int h0: 620
    property color bgColor: Theme.window          // цвет окна и шапки
    default property alias content: body.data
    property bool overlayBar: false               // шапка прозрачная поверх содержимого (приложение рисует свою)
    property bool ctrlRight: false                // кнопки справа в стиле Windows (— ☐ ✕) вместо трёх «светофоров»
    property real cornerRad: 12
    property bool maxed: false                    // окно растянуто по рабочей области
    readonly property bool keepAlive: Quickshell.env("SSABITOV_KEEP") === "1"
    readonly property bool preload: Quickshell.env("SSABITOV_PRELOAD") === "1"
    readonly property string showFile: Quickshell.env("SSABITOV_SHOWFILE")
    // полный экран = окно занимает весь экран (так его делает композитор)
    readonly property bool fs: !!screen && width >= screen.width && height >= screen.height
    readonly property int barH: 38
    readonly property int edge: 5                 // толщина «ловушки» для растягивания
    readonly property real rad: (fs || maxed) ? 0 : cornerRad
    property bool closing: false

    title: appTitle
    implicitWidth: w0
    implicitHeight: h0
    minimumSize: Qt.size(Math.min(w0, 420), Math.min(h0, 320))
    color: "transparent"
    visible: !preload
    onVisibleChanged: {
        if (visible) { closing = false; maxed = false; frame.reset() }
        else if (!keepAlive) Qt.quit()
    }

    // ---------- команды окну ----------
    // из песочницы — только просьбой через портал; «Настройки» (без песочницы) — напрямую
    function ctl(action) {
        if (Quickshell.env("SSABITOV_SANDBOX") === "1") {
            Quickshell.execDetached(["sh", "-c",
                'd="$1/ssabitov-portal"; [ -d "$d" ] || exit 0; f="w$$-$2"; printf "window\\n%s\\n" "$3" > "$d/.$f" && mv "$d/.$f" "$d/$f"',
                "sh", Quickshell.env("XDG_RUNTIME_DIR"), String(Date.now()), action])
        } else {
            Quickshell.execDetached(["ssabitov-winctl", action, w.appTitle])
        }
    }
    function toggleMax() { if (fs) { toggleFull(); return } maxed = !maxed; ctl(maxed ? "max" : "restore") }
    function toggleFull() { ctl(fs ? "unfull" : "full") }
    function minimize() { ctl("min") }
    // закрыть с анимацией: быстрые приложения прячутся, остальные завершаются
    function closeWin() {
        if (closing) return
        closing = true
        if (fs) ctl("unfull")
        out.start()
    }
    function reveal() { if (!visible) visible = true }

    // быстрый повторный запуск: ssabitov-run записывает в файл — окно показывается снова
    FileView {
        path: w.showFile
        watchChanges: w.showFile !== ""
        onFileChanged: w.reveal()
    }

    // ---------- вид ----------
    Item {
        id: frame
        anchors.fill: parent
        opacity: 0
        scale: Theme.reduceMotion ? 1 : 0.94
        function reset() { out.stop(); appear.stop(); opacity = 0; scale = Theme.reduceMotion ? 1 : 0.94; appear.start() }
        Component.onCompleted: if (w.visible) appear.start()
        ParallelAnimation {
            id: appear
            NumberAnimation { target: frame; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: frame; property: "scale"; to: 1; duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot }
        }
        SequentialAnimation {
            id: out
            ParallelAnimation {
                NumberAnimation { target: frame; property: "opacity"; to: 0; duration: Theme.fast; easing.type: Easing.InCubic }
                NumberAnimation { target: frame; property: "scale"; to: Theme.reduceMotion ? 1 : 0.95; duration: Theme.fast; easing.type: Easing.InCubic }
            }
            ScriptAction { script: { if (w.keepAlive) w.visible = false; else Qt.quit() } }
        }

        // ----- корпус окна (со скруглёнными углами) -----
        Rectangle {
            id: shell
            anchors.fill: parent
            radius: w.rad
            color: w.bgColor
            border.width: 1; border.color: Theme.stroke
            Behavior on color { ColorAnimation { duration: Theme.normal } }
            Behavior on radius { NumberAnimation { duration: Theme.fast } }
        }

        // ----- содержимое приложения -----
        // нижний край оставлен пустым на радиус скругления — чтобы содержимое не торчало из углов
        Item {
            id: body
            clip: true
            x: 1; y: (w.fs || w.overlayBar) ? 0 : w.barH
            width: parent.width - 2
            height: parent.height - y - (w.rad > 0 ? w.rad : 1)
            Behavior on y { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        }

        // ----- шапка -----
        Item {
            id: bar
            x: 0; width: parent.width; height: w.barH
            readonly property bool act: bar.Window.active !== false
            // в полном экране шапка прячется и выезжает у верхнего края
            property bool peek: false
            y: (w.fs && !peek && !lights.hot && !rc.hot) ? -w.barH - 2 : 0
            z: 20
            Behavior on y { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
            Rectangle {   // подложка шапки в полном экране (чтобы поверх содержимого читалась)
                anchors.fill: parent; visible: w.fs; color: w.bgColor
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.stroke }
            }
            Rectangle { visible: !w.fs && !w.overlayBar; anchors.bottom: parent.bottom; anchors.bottomMargin: 0; x: 1; width: parent.width - 2; height: 1; color: Theme.stroke }

            Text {
                visible: !w.overlayBar
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2 * 96)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: w.appTitle
                color: bar.act ? Theme.titleInk : Theme.faint
                font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }

            // перетаскивание за шапку (левая кнопка мыши), двойной клик — растянуть
            MouseArea {
                id: dragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                property point p0
                property bool moving: false
                onPressed: m => { p0 = Qt.point(m.x, m.y); moving = false }
                onPressedChanged: if (!pressed) moving = false
                onCanceled: moving = false
                onPositionChanged: m => {
                    if (pressed && !moving && !w.maxed && !w.fs && (Math.abs(m.x - p0.x) > 3 || Math.abs(m.y - p0.y) > 3)) { moving = true; w.startSystemMove() }
                }
                onDoubleClicked: w.toggleMax()
            }

            // три кнопки слева, как в macOS
            Item {
                id: lights
                visible: !w.ctrlRight
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 3 * 12 + 2 * 8; height: 20
                readonly property bool hot: grp.containsMouse
                MouseArea { id: grp; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: [
                            { a: "close", c: "#ff5f57", d: "#e0443e" },
                            { a: "min",   c: "#febc2e", d: "#d89e24" },
                            { a: "full",  c: "#28c840", d: "#1aab29" }
                        ]
                        Rectangle {
                            id: dot
                            required property var modelData
                            width: 12; height: 12; radius: 6
                            readonly property bool colored: bar.act || lights.hot
                            color: !colored ? (Theme.light ? "#c9ccd2" : "#4a4d57") : (dm.pressed ? modelData.d : modelData.c)
                            border.width: 1; border.color: !colored ? Theme.stroke : Qt.darker(modelData.c, 1.25)
                            Behavior on color { ColorAnimation { duration: 90 } }
                            Canvas {
                                anchors.centerIn: parent
                                width: 8; height: 8
                                visible: lights.hot && dot.colored
                                property bool fullState: w.fs || w.maxed
                                onVisibleChanged: if (visible) requestPaint()
                                onFullStateChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d"); c.reset()
                                    c.strokeStyle = "rgba(60,20,20,0.75)"; c.fillStyle = "rgba(60,20,20,0.75)"; c.lineWidth = 1.2; c.lineCap = "round"; c.lineJoin = "round"
                                    const a = dot.modelData.a
                                    if (a === "close") { c.beginPath(); c.moveTo(1.2, 1.2); c.lineTo(6.8, 6.8); c.moveTo(6.8, 1.2); c.lineTo(1.2, 6.8); c.stroke() }
                                    else if (a === "min") { c.beginPath(); c.moveTo(1, 4); c.lineTo(7, 4); c.stroke() }
                                    else if (fullState) {   // «свернуть из полного экрана»: две стрелки внутрь
                                        c.beginPath(); c.moveTo(1, 4.6); c.lineTo(3.4, 4.6); c.lineTo(3.4, 7); c.closePath(); c.fill()
                                        c.beginPath(); c.moveTo(7, 3.4); c.lineTo(4.6, 3.4); c.lineTo(4.6, 1); c.closePath(); c.fill()
                                    } else {                 // «на весь экран»: две стрелки наружу
                                        c.beginPath(); c.moveTo(1, 7); c.lineTo(1, 4.2); c.lineTo(3.8, 7); c.closePath(); c.fill()
                                        c.beginPath(); c.moveTo(7, 1); c.lineTo(7, 3.8); c.lineTo(4.2, 1); c.closePath(); c.fill()
                                    }
                                }
                            }
                            MouseArea {
                                id: dm; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
                                onClicked: m => {
                                    const a = dot.modelData.a
                                    if (a === "close") w.closeWin()
                                    else if (a === "min") w.minimize()
                                    else if (m.modifiers & Qt.AltModifier) w.toggleFull()
                                    else w.toggleMax()
                                }
                            }
                        }
                    }
                }
            }
        }

        // ----- кнопки справа (стиль Windows) -----
        Row {
            id: rc
            visible: w.ctrlRight
            z: 25
            anchors.right: parent.right; anchors.rightMargin: 10; y: bar.y + 8
            spacing: 2
            readonly property bool hot: hv.hovered
            HoverHandler { id: hv }
            Repeater {
                model: ["min", "max", "close"]
                Rectangle {
                    id: cb
                    required property string modelData
                    width: 42; height: 32; radius: 8
                    color: cm.pressed ? (modelData === "close" ? "#c50f1f" : "#33ffffff")
                         : cm.containsMouse ? (modelData === "close" ? "#e81123" : "#22ffffff") : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                    readonly property color ink: bar.act || cm.containsMouse ? "#f2f4fa" : "#8b93a8"
                    Rectangle { visible: cb.modelData === "min"; anchors.centerIn: parent; width: 11; height: 1.3; color: cb.ink }
                    Rectangle {
                        visible: cb.modelData === "max" && !(w.maxed || w.fs); anchors.centerIn: parent
                        width: 10; height: 10; radius: 1.5; color: "transparent"; border.width: 1.3; border.color: cb.ink
                    }
                    Item {
                        visible: cb.modelData === "max" && (w.maxed || w.fs); anchors.centerIn: parent; width: 11; height: 11
                        Rectangle { x: 2; y: 0; width: 9; height: 9; radius: 1.5; color: "transparent"; border.width: 1.3; border.color: cb.ink }
                        Rectangle { x: 0; y: 2; width: 9; height: 9; radius: 1.5; color: "transparent"; border.width: 1.3; border.color: cb.ink }
                    }
                    Item {
                        visible: cb.modelData === "close"; anchors.centerIn: parent; width: 12; height: 12
                        Rectangle { anchors.centerIn: parent; width: 15; height: 1.3; rotation: 45; color: cb.ink }
                        Rectangle { anchors.centerIn: parent; width: 15; height: 1.3; rotation: -45; color: cb.ink }
                    }
                    MouseArea {
                        id: cm; anchors.fill: parent; hoverEnabled: true
                        onClicked: m => {
                            if (cb.modelData === "close") w.closeWin()
                            else if (cb.modelData === "min") w.minimize()
                            else w.toggleMax()
                        }
                    }
                }
            }
        }

        // полоска у верхнего края: подвести мышь — шапка выедет (только в полном экране)
        MouseArea {
            visible: w.fs
            x: 0; y: 0; width: parent.width; height: 6; z: 30
            hoverEnabled: true; acceptedButtons: Qt.NoButton
            onEntered: bar.peek = true
            onExited: peekOff.restart()
        }
        Timer { id: peekOff; interval: 900; onTriggered: { bar.peek = false } }

        // ----- края и углы: растягивание окна -----
        Repeater {
            model: (w.maxed || w.fs) ? [] : [
                { e: Qt.TopEdge,                    cur: Qt.SizeVerCursor,   ax: "t" },
                { e: Qt.BottomEdge,                 cur: Qt.SizeVerCursor,   ax: "b" },
                { e: Qt.LeftEdge,                   cur: Qt.SizeHorCursor,   ax: "l" },
                { e: Qt.RightEdge,                  cur: Qt.SizeHorCursor,   ax: "r" },
                { e: Qt.TopEdge | Qt.LeftEdge,      cur: Qt.SizeFDiagCursor, ax: "tl" },
                { e: Qt.TopEdge | Qt.RightEdge,     cur: Qt.SizeBDiagCursor, ax: "tr" },
                { e: Qt.BottomEdge | Qt.LeftEdge,   cur: Qt.SizeBDiagCursor, ax: "bl" },
                { e: Qt.BottomEdge | Qt.RightEdge,  cur: Qt.SizeFDiagCursor, ax: "br" }
            ]
            MouseArea {
                required property var modelData
                readonly property bool corner: modelData.ax.length === 2
                readonly property int k: corner ? 12 : w.edge
                z: 100
                cursorShape: modelData.cur
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                x: modelData.ax.indexOf("l") >= 0 ? 0 : (modelData.ax.indexOf("r") >= 0 ? frame.width - k : (corner ? 0 : 12))
                y: modelData.ax.indexOf("t") >= 0 ? 0 : (modelData.ax.indexOf("b") >= 0 ? frame.height - k : (corner ? 0 : 12))
                width: (modelData.ax === "t" || modelData.ax === "b") ? frame.width - 24 : k
                height: (modelData.ax === "l" || modelData.ax === "r") ? frame.height - 24 : k
                onPressed: w.startSystemResize(modelData.e)
            }
        }
    }

    Shortcut { sequences: ["Ctrl+W"]; onActivated: w.closeWin() }
    Shortcut { sequences: ["Ctrl+Q"]; onActivated: Qt.quit() }
    Shortcut { sequences: ["F11", "Ctrl+Meta+F"]; onActivated: w.toggleFull() }
    Shortcut { sequences: ["Escape"]; enabled: w.fs; onActivated: w.toggleFull() }
}
