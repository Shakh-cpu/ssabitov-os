// Окно «Свойства»
import QtQuick

Item {
    id: inf
    anchors.fill: parent
    z: 850
    property var item: null
    property bool shown: false
    property var rows: []
    visible: shown || card.opacity > 0
    function show(it) {
        item = it; shown = true
        rows = [["Тип", it.kind], ["Где", it.path.substring(0, it.path.lastIndexOf("/")).replace(Fm.home, "~") || "/"], ["Изменён", Fm.dateText(it.mtime)], ["Размер", it.dir ? "считается…" : App.humanSize(it.size) + " (" + it.size.toLocaleString(Qt.locale("ru_RU"), "f", 0) + " байт)"]]
        App.qa('stat -c "%A|%U|%W" -- "$1"; [ -d "$1" ] && du -sb -- "$1" | cut -f1 && find "$1" -mindepth 1 | wc -l', [it.path], out => {
            if (inf.item !== it) return
            const s = (out[0] || "").split("|")
            const r = inf.rows.slice()
            if (it.dir) r[3] = ["Размер", App.humanSize(+out[1] || 0) + " · объектов: " + (out[2] || 0)]
            if (s[2] && +s[2] > 0) r.push(["Создан", Fm.dateText(+s[2])])
            r.push(["Права", s[0] || "—"])
            inf.rows = r
        })
    }
    Rectangle { anchors.fill: parent; color: "#55000000"; opacity: inf.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        MouseArea { anchors.fill: parent; enabled: inf.shown; onClicked: inf.shown = false } }
    Rectangle {
        id: card
        anchors.centerIn: parent; width: 380; height: col.height + 36; radius: 14
        color: Theme.light ? "#fbfbfd" : "#2a2b33"; border.color: Theme.stroke
        opacity: inf.shown ? 1 : 0; scale: inf.shown ? 1 : 0.9
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
        MouseArea { anchors.fill: parent }
        Column {
            id: col; x: 18; y: 18; width: parent.width - 36; spacing: 6
            Row {
                spacing: 12
                FileIcon { item: inf.item || {}; size: 56 }
                Text { width: 270; anchors.verticalCenter: parent.verticalCenter; text: inf.item ? inf.item.name : ""; wrapMode: Text.WrapAnywhere; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            }
            Item { width: 1; height: 6 }
            Repeater {
                model: inf.rows
                Row {
                    required property var modelData
                    Text { width: 90; text: modelData[0]; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                    Text { width: col.width - 90; text: modelData[1]; wrapMode: Text.WrapAnywhere; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                }
            }
            Item { width: 1; height: 6 }
            Btn { anchors.right: parent.right; text: "Готово"; primary: true; onClicked: inf.shown = false }
        }
    }
}
