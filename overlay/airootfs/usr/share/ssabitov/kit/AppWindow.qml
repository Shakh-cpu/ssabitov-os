// Окно встроенного приложения: фон, плавное появление, Ctrl+W/Ctrl+Q — закрыть
import Quickshell
import QtQuick

FloatingWindow {
    id: w
    property string appTitle: ""
    property int w0: 900
    property int h0: 620
    default property alias content: body.data
    title: appTitle
    implicitWidth: w0
    implicitHeight: h0
    minimumSize: Qt.size(Math.min(w0, 420), Math.min(h0, 320))
    color: Theme.window
    onVisibleChanged: if (!visible) Qt.quit()
    Behavior on color { ColorAnimation { duration: Theme.normal } }

    Item {
        id: body
        anchors.fill: parent
        opacity: 0
        scale: Theme.reduceMotion ? 1 : 0.965
        Component.onCompleted: appear.start()
        ParallelAnimation {
            id: appear
            NumberAnimation { target: body; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: body; property: "scale"; to: 1; duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot }
        }
    }
    Shortcut { sequences: ["Ctrl+W", "Ctrl+Q"]; onActivated: Qt.quit() }
}
