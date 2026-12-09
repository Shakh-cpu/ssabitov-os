import QtQuick

Page {
    id: pg
    title: "Обновления"
    subtitle: "Новые версии системы и программ"
    property var list: []
    property bool checking: false
    property bool checked: false
    property string last: ""
    function check() {
        if (Sys.isLive) return
        checking = true
        Sys.q("checkupdates 2>/dev/null", out => { pg.list = out; pg.checking = false; pg.checked = true })
    }
    property bool auto: true
    property string autoSt: ""
    property bool needReboot: false
    function readAuto() {
        if (Sys.isLive) return
        Sys.root(["autoupdate", "status"], out => {
            pg.auto = out[0] !== "off"
            const st = (out[1] || "").split(" ")
            pg.autoSt = st[0] === "ok" ? "Последняя автоустановка: " + new Date(+st[1] * 1000).toLocaleString(Qt.locale(), "d MMM, HH:mm")
                      : st[0] === "fail" ? "Последняя попытка не удалась — повторится завтра" : st[0] === "offline" ? "Нет интернета — повторится позже" : "Ещё не запускалась"
            pg.needReboot = out[2] === "reboot"
        })
    }
    Component.onCompleted: { readAuto(); Sys.q("grep 'starting full system upgrade' /var/log/pacman.log 2>/dev/null | tail -n1 | cut -c2-17", out => pg.last = out[0] || ""); check() }
    Group {
        SRow {
            first: true; icon: "refresh"; iconBg: "#0a84ff"
            title: Sys.isLive ? "Обновления доступны после установки" : pg.checking ? "Проверка обновлений…" : (!pg.checked ? "Обновления не проверялись" : (pg.list.length === 0 ? "Система обновлена ✓" : "Доступно обновлений: " + pg.list.length))
            sub: pg.last !== "" ? "Последнее обновление: " + pg.last.replace("T", " ") : ""
            Btn { visible: !Sys.isLive; text: "Проверить"; busy: pg.checking; onClicked: pg.check() }
            Btn { visible: pg.list.length > 0; text: "Обновить всё"; primary: true; onClicked: Sys.run(["foot", "-T", "Обновление", "ssabitov-update"]) }
        }
        SRow {
            visible: !Sys.isLive
            title: "Автоматические обновления безопасности"
            sub: pg.autoSt !== "" ? "Раз в сутки, в фоне. " + pg.autoSt : "Раз в сутки, в фоне"
            Toggle { on: pg.auto; onToggled: { const n = pg.auto ? "off" : "on"; Sys.root(["autoupdate", n], (o, c) => { if (c === 0) pg.auto = n === "on" }) } }
        }
        SRow {
            visible: !Sys.isLive && pg.auto
            title: "Установить сейчас"; sub: "Запустить автообновление в фоне"
            Btn { text: "Запустить"; onClicked: { Sys.root(["autoupdate", "now"], () => {}); Sys.toast("Обновление запущено в фоне") } }
        }
        SRow {
            visible: pg.needReboot
            icon: "refresh"; iconBg: "#ff9f0a"; title: "Нужна перезагрузка"; sub: "Обновилось ядро системы"
            Btn { text: "Перезагрузить"; primary: true; onClicked: Sys.run(["systemctl", "reboot"]) }
        }
    }
    Group {
        visible: pg.list.length > 0
        title: "Что обновится"
        Repeater {
            model: pg.list.slice(0, 60)
            SRow {
                required property var modelData
                required property int index
                first: index === 0
                title: modelData.split(" ")[0]
                Text { text: modelData.split(" ").slice(1).join(" "); color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
            }
        }
    }
}
