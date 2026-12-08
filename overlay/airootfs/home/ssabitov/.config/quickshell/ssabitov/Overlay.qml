// Полноэкранное прозрачное окно для всплывающих панелей: клик мимо или Esc закрывает
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: ov
    property real t: 0
    property bool exclusiveKeys: false
    property bool dim: false
    property string ns: "ssabitov-popup"
    signal dismissed()
    default property alias content: holder.data
    screen: Quickshell.screens[0]
    visible: t > 0.002
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: ns
    WlrLayershell.keyboardFocus: exclusiveKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: ov.dim ? 0.35 * ov.t : 0 }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: { ov.dismissed(); Os.close() }
    }
    Item {
        id: holder
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: { ov.dismissed(); Os.close() }
    }
}
