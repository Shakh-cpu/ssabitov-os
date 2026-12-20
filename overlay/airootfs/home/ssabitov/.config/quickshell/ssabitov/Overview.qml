// Обзор всех окон (Super+Tab): живые миниатюры, клик — перейти, × или средняя кнопка — закрыть
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: ov
    property real t: Os.panel === "overview" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: t > 0.002
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "ssabitov-overview"
    WlrLayershell.keyboardFocus: Os.panel === "overview" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    readonly property var wins: Os.windows
    readonly property int n: Math.max(1, wins.length)
    readonly property int cols: Math.min(n, n <= 2 ? n : n <= 4 ? 2 : n <= 9 ? 3 : 4)
    readonly property int rowsN: Math.ceil(n / cols)
    readonly property real cw: Math.min(520, (width - 160 - (cols - 1) * 28) / cols)
    readonly property real ch: Math.min(cw * 0.62 + 40, (height - 260 - (rowsN - 1) * 28) / rowsN)

    Item {
        anchors.fill: parent
        opacity: ov.t
        Image { anchors.fill: parent; source: Os.wallStill !== "" ? "file://" + Os.wallStill : ""; sourceSize: Qt.size(96, 54); fillMode: Image.PreserveAspectCrop; smooth: true }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.4 }
    }
    MouseArea { anchors.fill: parent; onClicked: Os.close() }
    Item { anchors.fill: parent; focus: true; Keys.onEscapePressed: Os.close() }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter; y: 64
        text: ov.wins.length === 0 ? "Нет открытых окон" : "Открытые окна · " + ov.wins.length
        color: "white"; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.DemiBold
        opacity: ov.t
    }
    Grid {
        anchors.centerIn: parent; anchors.verticalCenterOffset: 10
        columns: ov.cols; spacing: 28
        Repeater {
            model: ov.t > 0 ? ov.wins : []
            Item {
                id: card
                required property var modelData
                required property int index
                readonly property var a: Os.appById(modelData.app, modelData.title)
                width: ov.cw; height: ov.ch
                readonly property real p: Theme.clamp01(ov.t * 2 - index * 0.1)
                opacity: p; scale: (0.75 + 0.25 * Theme.backOut(p)) * (cm.containsMouse ? 1.03 : 1)
                Behavior on scale { enabled: card.p >= 1; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                WinThumb { anchors.fill: parent; anchors.bottomMargin: 36; win: card.modelData }
                Rectangle {
                    anchors.fill: parent; anchors.bottomMargin: 36; radius: 10; color: "transparent"
                    border.color: cm.containsMouse || card.modelData.focused ? Theme.accent : "#33ffffff"; border.width: cm.containsMouse ? 3 : 1
                }
                Text {
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 20; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: (card.modelData.min ? "Свёрнуто · " : "") + (card.modelData.title || (card.a ? card.a.name : card.modelData.app))
                    color: "white"; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold
                    style: Text.Raised; styleColor: "#80000000"
                }
                MouseArea {
                    id: cm; anchors.fill: parent; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: m => { if (m.button === Qt.MiddleButton) Os.closeWindow(card.modelData.id); else { Os.close(); Os.focusWindow(card.modelData) } }
                }
                Rectangle {
                    visible: cm.containsMouse || xm.containsMouse
                    x: -10; y: -10; width: 28; height: 28; radius: 14; color: "#ee2c2f3c"; border.color: "#40ffffff"
                    Text { anchors.centerIn: parent; text: "×"; color: "white"; font.pixelSize: 17 }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: Os.closeWindow(card.modelData.id) }
                }
            }
        }
    }
}
