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
    readonly property bool isVid: Os.isVideo(Os.wallpaper)
    // видео не видно или батарея садится — пауза
    readonly property bool vidPaused: Os.locked || Os.gameMode || (Os.battery >= 0 && Os.battery < 20 && !Os.charging)
        || Os.windows.some(x => x.vis && !x.min && (x.fs || (x.w >= w.width * 0.95 && x.h >= w.height * 0.85)))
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
            Component.onCompleted: source = w.isVid ? "" : "file://" + Os.wallpaper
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
            function onWallpaperChanged() {
                if (Os.isVideo(Os.wallpaper)) { freeImg.restart(); return }
                freeImg.stop()
                if (a.source.toString() === "") { a.source = "file://" + Os.wallpaper; return }
                b.source = "file://" + Os.wallpaper
            }
        }
        // включили видео — картинка больше не нужна, освобождаем память
        Timer { id: freeImg; interval: 1500; onTriggered: { a.source = ""; b.source = "" } }
        Loader {
            id: vid
            anchors.fill: parent
            active: w.isVid
            source: "WallVideo.qml"
            onLoaded: {
                item.path = Qt.binding(() => Os.wallpaper)
                item.paused = Qt.binding(() => w.vidPaused)
                item.failed.connect(() => { Os.toast("Видео не воспроизводится — включены обычные обои"); Os.setWallpaper(Os.defaultWall) })
            }
        }
    }
}
