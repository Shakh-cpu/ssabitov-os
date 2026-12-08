import QtQuick

Page {
    id: pg
    title: "Bluetooth"
    subtitle: "Наушники, колонки, мыши, клавиатуры и геймпады"
    property bool checked: false
    property bool adapter: false
    property bool on: false
    property string name: ""
    property var devs: []
    property bool scanning: false
    property string busy: ""
    function refresh() {
        Sys.q("if [ -z \"$(bluetoothctl list 2>/dev/null)\" ]; then echo A:none; exit 0; fi; echo A:yes; bluetoothctl show | sed -n 's/^\\s*Alias: /N:/p; s/^\\s*Powered: /P:/p'; bluetoothctl devices Connected | sed 's/^/C:/'; bluetoothctl devices Paired | sed 's/^/R:/'; bluetoothctl devices | sed 's/^/D:/'", out => {
            pg.checked = true
            let con = {}, paired = {}, list = []
            for (const l of out) {
                if (l === "A:none") { pg.adapter = false; pg.devs = []; return }
                if (l === "A:yes") pg.adapter = true
                if (l.startsWith("N:")) pg.name = l.slice(2)
                if (l.startsWith("P:")) pg.on = l.indexOf("yes") !== -1
                const m = l.match(/^([CRD]):Device ([0-9A-Fa-f:]{17}) (.*)$/)
                if (!m) continue
                if (m[1] === "C") con[m[2]] = true
                else if (m[1] === "R") paired[m[2]] = true
                else list.push({ mac: m[2], name: m[3] })
            }
            for (const d of list) { d.connected = !!con[d.mac]; d.paired = !!paired[d.mac] }
            list.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired))
            pg.devs = list
        })
    }
    function act(cmd, mac, label) {
        busy = mac
        Sys.query(["ssabitov-bt", cmd, mac], (o, code) => { pg.busy = ""; Sys.toast(code === 0 ? label : "Не получилось. Включите на устройстве режим сопряжения."); pg.refresh() })
    }
    Component.onCompleted: refresh()
    Timer { interval: 3000; running: pg.scanning; repeat: true; onTriggered: pg.refresh() }

    Group {
        visible: pg.checked && !pg.adapter
        SRow { first: true; icon: "bluetooth"; iconBg: "#8e8e93"; title: "Bluetooth-адаптер не найден"; sub: "На этом компьютере нет Bluetooth или он выключен в BIOS. Подключите USB-адаптер — он заработает сразу." }
    }
    Group {
        visible: pg.adapter
        SRow {
            first: true; icon: "bluetooth"; title: "Bluetooth"
            sub: pg.on ? "Включён · виден как «" + (pg.name || Sys.hostname) + "»" : "Выключен"
            Toggle { on: pg.on; onToggled: { pg.on = !pg.on; Sys.q("rfkill unblock bluetooth 2>/dev/null; bluetoothctl power " + (pg.on ? "on" : "off"), () => pg.refresh()) } }
        }
    }
    Group {
        visible: pg.adapter && pg.on
        title: "Устройства"
        footer: pg.scanning ? "Идёт поиск… Включите на устройстве режим сопряжения (обычно долгое нажатие кнопки питания)." : ""
        Repeater {
            model: pg.devs
            SRow {
                id: d
                required property var modelData
                required property int index
                first: index === 0
                icon: "bluetooth"; iconBg: modelData.connected ? Theme.accent : "#8e8e93"
                title: modelData.name
                sub: pg.busy === modelData.mac ? "Подождите…" : (modelData.connected ? "Подключено" : (modelData.paired ? "Сопряжено, не подключено" : "Новое устройство"))
                Btn { text: d.modelData.connected ? "Отключить" : "Подключить"; primary: !d.modelData.connected; busy: pg.busy === d.modelData.mac; onClicked: pg.act(d.modelData.connected ? "disconnect" : "connect", d.modelData.mac, (d.modelData.connected ? "Отключено: " : "Подключено: ") + d.modelData.name) }
                Btn { visible: d.modelData.paired; text: "Забыть"; onClicked: pg.act("remove", d.modelData.mac, "Устройство удалено: " + d.modelData.name) }
            }
        }
        SRow { visible: pg.devs.length === 0; first: true; title: "Устройств пока нет"; sub: "Нажмите «Найти устройства»" }
    }
    Btn {
        visible: pg.adapter && pg.on
        text: pg.scanning ? "Поиск устройств…" : "Найти устройства"; primary: true; disabled: pg.scanning
        onClicked: { pg.scanning = true; Sys.query(["bluetoothctl", "--timeout", "15", "scan", "on"], () => { pg.scanning = false; pg.refresh() }) }
    }
}
