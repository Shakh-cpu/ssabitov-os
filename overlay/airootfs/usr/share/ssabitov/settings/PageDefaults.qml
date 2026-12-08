import QtQuick

Page {
    id: pg
    title: "Приложения по умолчанию"
    subtitle: "Какой программой открывать ссылки, папки, фото, видео, музыку и документы"
    readonly property var cats: [
        { t: "Браузер", i: "globe", c: "#0a84ff", mime: "x-scheme-handler/https", all: ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"] },
        { t: "Файлы и папки", i: "disk", c: "#64d2ff", mime: "inode/directory", all: ["inode/directory"] },
        { t: "Изображения", i: "palette", c: "#bf5af2", mime: "image/png", all: ["image/png", "image/jpeg", "image/webp", "image/gif"] },
        { t: "Видео", i: "monitor", c: "#ff375f", mime: "video/mp4", all: ["video/mp4", "video/x-matroska", "video/webm"] },
        { t: "Музыка", i: "volume", c: "#ff9f0a", mime: "audio/mpeg", all: ["audio/mpeg", "audio/flac", "audio/ogg"] },
        { t: "Текст", i: "keyboard", c: "#8e8e93", mime: "text/plain", all: ["text/plain"] },
        { t: "PDF-документы", i: "info", c: "#ff453a", mime: "application/pdf", all: ["application/pdf"] }
    ]
    Repeater {
        model: pg.cats
        Group {
            id: g
            required property var modelData
            required property int index
            title: index === 0 ? "Открывать с помощью" : ""
            property var opts: []         // [id, имя]
            property string cur: ""
            Component.onCompleted: Sys.query(["ssabitov-defaults", "list", modelData.mime], out => {
                g.cur = out[0] || ""
                g.opts = out.slice(1).map(l => l.split("\t"))
            })
            SRow {
                first: true; icon: g.modelData.i; iconBg: g.modelData.c; title: g.modelData.t
                sub: g.opts.length === 0 ? "Подходящих программ не установлено" : ""
                Pick {
                    width: 240; visible: g.opts.length > 0
                    model: g.opts.map(o => o[1])
                    current: g.opts.map(o => o[0]).indexOf(g.cur)
                    placeholder: "Не выбрано"
                    onPicked: i => { g.cur = g.opts[i][0]; Sys.run(["xdg-mime", "default", g.opts[i][0]].concat(g.modelData.all)); Sys.toast(g.modelData.t + ": " + g.opts[i][1]) }
                }
            }
        }
    }
}
