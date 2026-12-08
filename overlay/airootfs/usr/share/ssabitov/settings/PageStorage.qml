import QtQuick

Page {
    id: pg
    title: "Память и диск"
    subtitle: "Свободное место, оперативная память и очистка"
    property var disk: [0, 0, 0]     // всего, занято, свободно (ГБ)
    property var mem: [0, 0, 0]      // всего, занято, zram (МБ)
    property string trash: "…"
    property string cache: "…"
    property string pkg: "…"
    property var big: []
    function refresh() {
        Sys.q("df -BG --output=size,used,avail / | tail -n1; free -m | awk '/Mem:/{print $2, $3}'; swapon --show=SIZE --bytes --noheadings 2>/dev/null | awk '{s+=$1} END{print int(s/1048576)}'; du -sh \"$HOME/.local/share/Trash\" 2>/dev/null | cut -f1; du -sh \"$HOME/.cache\" 2>/dev/null | cut -f1; du -sh /var/cache/pacman/pkg 2>/dev/null | cut -f1", out => {
            const d = (out[0] || "").replace(/G/g, "").trim().split(/\s+/).map(Number)
            pg.disk = d.length === 3 ? d : [0, 0, 0]
            const m = (out[1] || "").split(" ").map(Number)
            pg.mem = [m[0] || 0, m[1] || 0, +out[2] || 0]
            pg.trash = out[3] || "0"; pg.cache = out[4] || "0"; pg.pkg = out[5] || "0"
        })
        Sys.q("du -sh \"$HOME\"/* 2>/dev/null | sort -rh | head -n 6", out => pg.big = out.map(l => l.split("\t")))
    }
    Component.onCompleted: refresh()
    component Bar: Rectangle {
        property real frac: 0
        property color fill: Theme.accent
        width: parent.width; height: 14; radius: 7; color: Theme.track
        Rectangle { width: parent.width * Math.min(1, parent.frac); height: parent.height; radius: 7; color: parent.fill; Behavior on width { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } } }
    }
    Group {
        title: "Диск"
        Item {
            width: parent.width; height: 92
            Column {
                x: 16; y: 14; width: parent.width - 32; spacing: 8
                Row {
                    width: parent.width
                    Text { text: "Системный диск"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width - fr.width }
                    Text { id: fr; text: "Свободно " + pg.disk[2] + " ГБ из " + pg.disk[0] + " ГБ"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                }
                Bar { frac: pg.disk[0] ? pg.disk[1] / pg.disk[0] : 0; fill: pg.disk[0] && pg.disk[2] / pg.disk[0] < 0.1 ? Theme.red : Theme.accent }
                Text { text: "Занято " + pg.disk[1] + " ГБ"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
            }
        }
    }
    Group {
        title: "Оперативная память"
        footer: "Сжатая подкачка zram позволяет работать с большим числом программ даже при малом объёме памяти."
        Item {
            width: parent.width; height: 92
            Column {
                x: 16; y: 14; width: parent.width - 32; spacing: 8
                Row {
                    width: parent.width
                    Text { text: "Используется " + (pg.mem[1] / 1024).toFixed(1) + " ГБ"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width - mt.width }
                    Text { id: mt; text: "из " + (pg.mem[0] / 1024).toFixed(1) + " ГБ · zram " + (pg.mem[2] / 1024).toFixed(1) + " ГБ"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                }
                Bar { frac: pg.mem[0] ? pg.mem[1] / pg.mem[0] : 0; fill: Theme.green }
            }
        }
    }
    Group {
        title: "Очистка"
        SRow { first: true; icon: "disk"; iconBg: "#8e8e93"; title: "Корзина"; sub: pg.trash; Btn { text: "Очистить"; onClicked: { Sys.sh("gio trash --empty"); pg.trash = "0"; Sys.toast("Корзина очищена") } } }
        SRow { title: "Кэш программ"; sub: pg.cache + " · миниатюры и временные файлы, безопасно удалять"; Btn { text: "Очистить"; onClicked: { Sys.sh("rm -rf \"$HOME/.cache/thumbnails\" \"$HOME/.cache/fontconfig\" \"$HOME/.cache/mesa_shader_cache\""); Qt.callLater(pg.refresh); Sys.toast("Кэш очищен") } } }
        SRow { title: "Загруженные пакеты обновлений"; sub: pg.pkg + " · старые версии программ"; Btn { text: "Очистить"; onClicked: Sys.root(["clean-cache"], (o, c) => { if (c === 0) { Sys.toast("Кэш пакетов очищен"); pg.refresh() } }) } }
    }
    Group {
        title: "Самые большие папки"
        Repeater {
            model: pg.big
            SRow {
                required property var modelData
                required property int index
                first: index === 0
                title: (modelData[1] || "").replace(Sys.home + "/", "")
                Text { text: modelData[0]; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                Btn { text: "Открыть"; onClicked: Sys.run(["ssabitov-run", "files", modelData[1]]) }
            }
        }
    }
}
