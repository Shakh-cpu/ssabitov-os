// Быстрый просмотр по пробелу (как Quick Look в macOS)
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: ql
    anchors.fill: parent
    z: 800
    property var item: null
    property bool shown: false
    property string text: ""
    visible: shown || card.opacity > 0
    function show(it) {
        item = it; text = ""; shown = true
        if (it && Fm.isText(it)) App.query(["head", "-c", "40000", "--", it.path], out => { if (ql.item === it) ql.text = out.join("\n") })
        if (it && it.dir) App.query(["du", "-sb", "--", it.path], out => { if (ql.item === it) ql.text = App.humanSize(+(out[0] || "0").split("\t")[0]) })
    }
    function close() { shown = false }
    Rectangle { anchors.fill: parent; color: "#66000000"; opacity: ql.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        MouseArea { anchors.fill: parent; enabled: ql.shown; onClicked: ql.close() } }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 760); height: Math.min(parent.height - 70, 560); radius: 14
        color: Theme.light ? "#fbfbfd" : "#26272f"; border.color: Theme.stroke
        opacity: ql.shown ? 1 : 0; scale: ql.shown ? 1 : 0.85
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: head; width: parent.width; height: 44; radius: 14; color: "transparent"
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 150; elide: Text.ElideMiddle; text: ql.item ? ql.item.name : ""; color: Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Btn { text: "Открыть"; primary: true; onClicked: { const it = ql.item; ql.close(); Fm.open(it) } }
                IconBtn { icon: "close"; onClicked: ql.close() }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
        }
        Item {
            anchors.top: head.bottom; anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 14
            Image {
                anchors.fill: parent; visible: ql.item && Fm.isImage(ql.item)
                source: ql.item && Fm.isImage(ql.item) ? Fm.fileUrl(ql.item.path) : ""
                fillMode: Image.PreserveAspectFit; asynchronous: true; smooth: true; mipmap: true
                sourceSize: Qt.size(1600, 1600)
            }
            Flickable {
                ScrollBar.vertical: ThinBar {}
                anchors.fill: parent; visible: ql.item && Fm.isText(ql.item); clip: true
                contentHeight: tx.height; boundsBehavior: Flickable.StopAtBounds
                Text { id: tx; width: parent.width; text: ql.text; wrapMode: Text.WrapAnywhere; color: Theme.fg; font.family: Theme.mono; font.pixelSize: 12; textFormat: Text.PlainText }
            }
            Column {
                anchors.centerIn: parent; spacing: 10
                visible: ql.item && !Fm.isImage(ql.item) && !Fm.isText(ql.item)
                FileIcon { anchors.horizontalCenter: parent.horizontalCenter; item: ql.item || {}; size: 128 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: ql.item ? ql.item.kind : ""; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: ql.item ? (ql.item.dir ? ql.text : App.humanSize(ql.item.size)) + " · " + Fm.dateText(ql.item.mtime) : ""; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
            }
        }
    }
}
