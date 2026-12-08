// Обои: плавная смена, лёгкий «наезд» при входе
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: w
    property real boot: 0
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "ssabitov-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "black"
    Item {
        anchors.fill: parent
        opacity: w.boot
        scale: 1.05 - 0.05 * w.boot
        Image {
            id: a
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(w.width, w.height)       // декодируем ровно под экран — меньше памяти
            asynchronous: true; cache: false; smooth: true
            Component.onCompleted: source = "file://" + Os.wallpaper
            onStatusChanged: if (status === Image.Error && Os.wallpaper !== Os.defaultWall) Os.wallpaper = Os.defaultWall
        }
        Image {
            id: b
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(w.width, w.height)
            asynchronous: true; cache: false; smooth: true
            opacity: 0
            scale: 1.04 - 0.04 * opacity
            onStatusChanged: if (status === Image.Ready && source !== a.source) fade.restart()
        }
        SequentialAnimation {
            id: fade
            NumberAnimation { target: b; property: "opacity"; from: 0; to: 1; duration: 750; easing.type: Easing.InOutCubic }
            ScriptAction { script: { a.source = b.source; b.opacity = 0; b.source = "" } }
        }
        Connections {
            target: Os
            function onWallpaperChanged() { b.source = "file://" + Os.wallpaper }
        }
    }
}
