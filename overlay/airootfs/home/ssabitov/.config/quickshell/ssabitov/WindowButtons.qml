// Кнопки окна в стиле macOS слева на заголовке окон других программ (Chrome и т. п.):
// красная — закрыть, жёлтая — свернуть, зелёная — растянуть по рабочей области
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: wb
    readonly property var w: {
        for (const x of Os.windows) if (x.focused && x.vis && !x.fs && x.dh > 0 && !x.min) return x
        return null
    }
    readonly property int dot: 12
    readonly property int gap: 8
    readonly property int pad: 12
    property real px: w ? w.x + 4 : 0
    property real py: w ? w.y + w.wy - w.dh : 0
    screen: Quickshell.screens[0]
    visible: w !== null && Os.panel !== "launcher" && Os.panel !== "overview" && Os.panel !== "switcher" && !Os.locked
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "ssabitov-winbuttons"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins { left: Math.max(0, Math.round(px)); top: Math.max(0, Math.round(py)) }
    implicitWidth: pad * 2 + dot * 3 + gap * 2
    implicitHeight: w ? w.dh : 28
    color: "transparent"

    Item {
        id: grp
        anchors.fill: parent
        readonly property bool hot: gm.containsMouse
        MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
        Row {
            x: wb.pad; anchors.verticalCenter: parent.verticalCenter
            spacing: wb.gap
            Repeater {
                model: [
                    { a: "close", c: "#ff5f57", d: "#e0443e", tip: "Закрыть" },
                    { a: "min",   c: "#febc2e", d: "#d89e24", tip: "Свернуть" },
                    { a: "full",  c: "#28c840", d: "#1aab29", tip: "Растянуть" }
                ]
                Rectangle {
                    id: b
                    required property var modelData
                    width: wb.dot; height: wb.dot; radius: wb.dot / 2
                    color: bm.pressed ? modelData.d : modelData.c
                    border.width: 1; border.color: Qt.darker(modelData.c, 1.25)
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Canvas {
                        anchors.centerIn: parent
                        width: 8; height: 8
                        visible: grp.hot
                        onVisibleChanged: if (visible) requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            c.strokeStyle = "rgba(60,20,20,0.75)"; c.fillStyle = "rgba(60,20,20,0.75)"; c.lineWidth = 1.2; c.lineCap = "round"
                            const a = b.modelData.a
                            if (a === "close") { c.beginPath(); c.moveTo(1.2, 1.2); c.lineTo(6.8, 6.8); c.moveTo(6.8, 1.2); c.lineTo(1.2, 6.8); c.stroke() }
                            else if (a === "min") { c.beginPath(); c.moveTo(1, 4); c.lineTo(7, 4); c.stroke() }
                            else {
                                c.beginPath(); c.moveTo(1, 7); c.lineTo(1, 4.2); c.lineTo(3.8, 7); c.closePath(); c.fill()
                                c.beginPath(); c.moveTo(7, 1); c.lineTo(7, 3.8); c.lineTo(4.2, 1); c.closePath(); c.fill()
                            }
                        }
                    }
                    MouseArea {
                        id: bm; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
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
}
