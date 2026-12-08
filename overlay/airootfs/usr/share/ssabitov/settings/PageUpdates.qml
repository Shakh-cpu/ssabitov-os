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
    Component.onCompleted: { Sys.q("grep 'starting full system upgrade' /var/log/pacman.log 2>/dev/null | tail -n1 | cut -c2-17", out => pg.last = out[0] || ""); check() }
    Group {
        SRow {
            first: true; icon: "refresh"; iconBg: "#0a84ff"
            title: Sys.isLive ? "Обновления доступны после установки" : pg.checking ? "Проверка обновлений…" : (!pg.checked ? "Обновления не проверялись" : (pg.list.length === 0 ? "Система обновлена ✓" : "Доступно обновлений: " + pg.list.length))
            sub: pg.last !== "" ? "Последнее обновление: " + pg.last.replace("T", " ") : ""
            Btn { visible: !Sys.isLive; text: "Проверить"; busy: pg.checking; onClicked: pg.check() }
            Btn { visible: pg.list.length > 0; text: "Обновить всё"; primary: true; onClicked: Sys.run(["foot", "-T", "Обновление", "ssabitov-update"]) }
        }
        SRow {
            title: "Проверять автоматически"; sub: "Уведомление, когда появятся обновления"
            Toggle { on: Sys.get("autoUpdates", true); onToggled: Sys.set("autoUpdates", !Sys.get("autoUpdates", true)) }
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
