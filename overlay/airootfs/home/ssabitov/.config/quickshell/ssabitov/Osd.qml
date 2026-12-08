// Индикатор громкости / яркости при нажатии клавиш
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: osd
    property real t: 0
    Behavior on t { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: t > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ssabitov-osd"
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true }
    margins { bottom: 110 }
    implicitWidth: 300; implicitHeight: 60
    color: "transparent"
    Connections { target: Os; function onOsdTickChanged() { osd.t = 1; hide.restart() } }
    Timer { id: hide; interval: 1500; onTriggered: osd.t = 0 }
    Glass {
        anchors.fill: parent; anchors.margins: 6
        radius: 24
        opacity: osd.t
        scale: 0.85 + 0.15 * Theme.backOut(osd.t)
        Row {
            anchors.centerIn: parent; spacing: 14
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: Theme.icon(Os.osdKind === "brightness" ? "sun-white" : (Os.muted || Os.osdValue === 0 ? "volume-off" : "volume"))
                sourceSize: Qt.size(44, 44); width: 22; height: 22
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 190; height: 8; radius: 4; color: Theme.track
                Rectangle {
                    height: parent.height; radius: 4; color: Theme.fg
                    width: parent.width * (Os.muted && Os.osdKind === "volume" ? 0 : Os.osdValue) / 100
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                text: Os.muted && Os.osdKind === "volume" ? "—" : Os.osdValue
                color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
            }
        }
    }
}
