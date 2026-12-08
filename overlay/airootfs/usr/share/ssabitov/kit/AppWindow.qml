// =====================================================================
//  Окно приложения Ssabitov — со своей шапкой.
//   • за шапку окно можно перетаскивать левой кнопкой мыши (двойной клик — развернуть);
//   • за любой край и угол окно можно растягивать;
//   • справа в шапке: свернуть, развернуть / вернуть, закрыть.
//  Перетаскивание и растягивание выполняет сам композитор (startSystemMove /
//  startSystemResize), поэтому работает плавно и без нагрузки на процессор.
//  Самодельная шапка не зависит от других файлов: её используют и «Настройки».
// =====================================================================
import Quickshell
import QtQuick

FloatingWindow {
    id: w
    property string appTitle: ""
    property int w0: 900
    property int h0: 620
    property color bgColor: Theme.window          // цвет окна и шапки
    default property alias content: body.data
    property bool maxed: false                    // окно развёрнуто
    readonly property int barH: 38
    readonly property int edge: 5                 // толщина «ловушки» для растягивания

    title: appTitle
    implicitWidth: w0
    implicitHeight: h0
    minimumSize: Qt.size(Math.min(w0, 420), Math.min(h0, 320))
    color: bgColor
    onVisibleChanged: if (!visible) Qt.quit()
    Behavior on color { ColorAnimation { duration: Theme.normal } }

    // ---------- команды окну (свернуть / развернуть) ----------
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
    function toggleMax() { maxed = !maxed; ctl(maxed ? "max" : "restore") }
    function minimize() { ctl("min") }

    // ---------- вид ----------
    Item {
        id: frame
        anchors.fill: parent
        opacity: 0
        scale: Theme.reduceMotion ? 1 : 0.965
        Component.onCompleted: appear.start()
        ParallelAnimation {
            id: appear
            NumberAnimation { target: frame; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: frame; property: "scale"; to: 1; duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot }
        }

        // ----- шапка -----
        Item {
            id: bar
            x: 0; y: 0; width: parent.width; height: w.barH
            readonly property bool act: bar.Window.active !== false

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.stroke }

            Text {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 3 * 48 * 2 - 24)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: w.appTitle
                color: bar.act ? Theme.titleInk : Theme.faint
                font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }

            // перетаскивание за шапку (левая кнопка мыши), двойной клик — развернуть
            MouseArea {
                id: dragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                property point p0
                property bool moving: false
                onPressed: m => { p0 = Qt.point(m.x, m.y); moving = false }
                onPositionChanged: m => {
                    if (pressed && !moving && !w.maxed && (Math.abs(m.x - p0.x) > 3 || Math.abs(m.y - p0.y) > 3)) { moving = true; w.startSystemMove() }
                }
                onDoubleClicked: w.toggleMax()
            }

            // кнопки справа
            Row {
                id: btns
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: [{ a: "min" }, { a: "max" }, { a: "close" }]
                    Rectangle {
                        id: b
                        required property var modelData
                        width: 40; height: 26; radius: 7
                        color: bm.pressed ? (modelData.a === "close" ? "#c4101f" : Theme.cardHi)
                             : bm.containsMouse ? (modelData.a === "close" ? "#e81123" : Theme.hover) : "transparent"
                        scale: bm.pressed ? 0.92 : 1
                        Behavior on color { ColorAnimation { duration: 110 } }
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        Canvas {
                            anchors.centerIn: parent
                            width: 12; height: 12
                            property bool hot: bm.containsMouse
                            property bool m: w.maxed
                            property color ink: hot && b.modelData.a === "close" ? "#ffffff" : Theme.titleInk
                            onHotChanged: requestPaint()
                            onMChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d"); c.reset()
                                c.strokeStyle = ink; c.lineWidth = 1.3; c.lineCap = "round"; c.lineJoin = "round"
                                c.beginPath()
                                if (b.modelData.a === "min") { c.moveTo(1, 6.5); c.lineTo(11, 6.5) }
                                else if (b.modelData.a === "close") { c.moveTo(1.5, 1.5); c.lineTo(10.5, 10.5); c.moveTo(10.5, 1.5); c.lineTo(1.5, 10.5) }
                                else if (m) { c.rect(1.5, 3.5, 7, 7); c.moveTo(3.5, 3.5); c.lineTo(3.5, 1.5); c.lineTo(10.5, 1.5); c.lineTo(10.5, 8.5); c.lineTo(8.5, 8.5) }
                                else c.rect(1.5, 1.5, 9, 9)
                                c.stroke()
                            }
                        }
                        MouseArea {
                            id: bm; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (b.modelData.a === "close") Qt.quit()
                                else if (b.modelData.a === "min") w.minimize()
                                else w.toggleMax()
                            }
                        }
                    }
                }
            }
        }

        // ----- содержимое приложения -----
        Item {
            id: body
            clip: true
            x: 0; y: w.barH
            width: parent.width; height: parent.height - w.barH
        }

        // тонкая рамка поверх всего (клики пропускает)
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.stroke; z: 50; enabled: false }

        // ----- края и углы: растягивание окна -----
        Repeater {
            model: w.maxed ? [] : [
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

    Shortcut { sequences: ["Ctrl+W", "Ctrl+Q"]; onActivated: Qt.quit() }
    Shortcut { sequences: ["F11"]; onActivated: w.toggleMax() }
}
