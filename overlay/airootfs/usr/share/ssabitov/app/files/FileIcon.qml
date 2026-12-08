// Значок файла или миниатюра картинки
import QtQuick

Item {
    id: fi
    property var item
    property int size: 64
    readonly property bool thumb: Fm.isImage(item) && item.size < 60000000
    width: size; height: size
    Image {
        id: ic
        anchors.fill: parent
        visible: !fi.thumb || th.status !== Image.Ready
        source: Fm.iconFor(fi.item)
        sourceSize: Qt.size(fi.size * 2, fi.size * 2)
        fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true; cache: true
    }
    Rectangle {
        visible: fi.thumb && th.status === Image.Ready
        anchors.centerIn: parent
        width: th.paintedWidth + 6; height: th.paintedHeight + 6; radius: 4
        color: Theme.light ? "#ffffff" : "#3a3b44"; border.color: Theme.stroke
        Image {
            id: th
            anchors.centerIn: parent
            width: fi.size - 6; height: fi.size - 6
            source: fi.thumb ? Fm.fileUrl(fi.item.path) : ""
            sourceSize: Qt.size(fi.size * 2, fi.size * 2)
            fillMode: Image.PreserveAspectFit; asynchronous: true; cache: true; smooth: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        }
    }
}
