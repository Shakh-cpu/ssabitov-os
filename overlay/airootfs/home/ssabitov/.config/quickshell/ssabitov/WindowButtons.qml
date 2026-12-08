// Кнопки окна справа на заголовке: свернуть / развернуть на весь экран / закрыть
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: wb
    readonly property var w: {
        for (const x of Os.windows) if (x.focused && x.vis && !x.fs && x.dh > 0 && !x.min) return x
        return null
    }
    readonly property int bw: 30          // ширина кнопки
    property real px: w ? w.x + w.w - bw * 3 - 4 : 0
    property real py: w ? w.y + w.wy - w.dh : 0
    Behavior on px { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    Behavior on py { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: w !== null && Os.panel !== "launcher" && Os.panel !== "overview" && Os.panel !== "switcher" && !Os.locked
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "ssabitov-winbuttons"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins { left: Math.max(0, Math.round(px)); top: Math.max(0, Math.round(py)) }
    implicitWidth: bw * 3 + 4
    implicitHeight: w ? w.dh : 28
    color: "transparent"

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: [{ a: "min", tip: "Свернуть" }, { a: "max", tip: "На весь экран" }, { a: "close", tip: "Закрыть" }]
            Rectangle {
                id: b
                required property var modelData
                width: wb.bw; height: wb.implicitHeight - 6; radius: 6
                color: bm.containsMouse ? (modelData.a === "close" ? "#e81123" : Theme.hover) : "transparent"
                Behavior on color { ColorAnimation { duration: 110 } }
                // значки рисуем линиями — чётко на любом масштабе
                Canvas {
                    anchors.centerIn: parent
                    width: 12; height: 12
                    property bool hot: bm.containsMouse
                    property bool maxed: wb.w ? !wb.w.fl : false
                    property color ink: hot && b.modelData.a === "close" ? "#ffffff" : Theme.titleInk
                    onHotChanged: requestPaint()
                    onMaxedChanged: requestPaint()
                    onInkChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        c.strokeStyle = ink; c.lineWidth = 1.3; c.lineCap = "round"
                        c.beginPath()
                        if (b.modelData.a === "min") { c.moveTo(1, 6.5); c.lineTo(11, 6.5) }
                        else if (b.modelData.a === "close") { c.moveTo(1.5, 1.5); c.lineTo(10.5, 10.5); c.moveTo(10.5, 1.5); c.lineTo(1.5, 10.5) }
                        else if (maxed) { c.rect(1.5, 3.5, 7, 7); c.moveTo(3.5, 3.5); c.lineTo(3.5, 1.5); c.lineTo(10.5, 1.5); c.lineTo(10.5, 8.5); c.lineTo(8.5, 8.5) }
                        else c.rect(1.5, 1.5, 9, 9)
                        c.stroke()
                    }
                }
                MouseArea {
                    id: bm; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (!wb.w) return
                        if (b.modelData.a === "close") Os.closeWindow(wb.w.id)
                        else if (b.modelData.a === "min") Os.minimizeWindow(wb.w.id)
                        else Os.maximizeWindow(wb.w.id)
                    }
                }
            }
        }
    }
}
