// Видеообои (mp4/webm/mkv): без звука, по кругу, кадр обрезается под экран.
// На паузе, когда их не видно (окно на весь экран, игра, блокировка) или батарея садится — не тратят процессор.
import QtQuick
import QtMultimedia

Item {
    id: vw
    property string path: ""
    property bool paused: false
    signal failed()
    opacity: 0
    Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
    MediaPlayer {
        id: mp
        source: vw.path !== "" ? "file://" + vw.path : ""
        loops: MediaPlayer.Infinite
        videoOutput: vo
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia && !vw.paused) play()
            if (mediaStatus === MediaPlayer.BufferedMedia || mediaStatus === MediaPlayer.BufferingMedia) vw.opacity = 1
            if (mediaStatus === MediaPlayer.InvalidMedia) vw.failed()
        }
        onErrorOccurred: vw.failed()
    }
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
    onPausedChanged: paused ? mp.pause() : mp.play()
    Component.onCompleted: if (!paused) mp.play()
}
