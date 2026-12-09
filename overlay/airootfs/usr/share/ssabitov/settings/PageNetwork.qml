import QtQuick

Page {
    id: pg
    title: sub === "wifi" ? "Wi-Fi" : sub === "adv" ? "Расширенные настройки сети" : "Wi-Fi и сеть"
    subtitle: sub === "wifi" ? "Доступные и сохранённые сети" : sub === "adv" ? "DNS, статический IP, скрытые сети" : "Подключение к интернету, сети Wi-Fi и сведения о соединении"
    property string sub: ""             // "", "wifi", "adv"
    property bool wifiOn: true
    property bool wifiDev: false
    property string wifiIf: ""
    property string eth: ""
    property string ethIf: ""
    property string cur: ""
    property var nets: []
    property var saved: []
    property var info: []
    property string ask: ""
    property bool busy: false
    property bool scanning: false
    property string actIf: ""           // устройство с активным соединением
    property string conName: ""
    function refresh() {
        scanning = true
        Sys.q("nmcli -t -f WIFI g; nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev; echo ---; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto 2>/dev/null; echo ===; nmcli -t -f NAME,TYPE con show", out => {
            const i = out.indexOf("---"), j = out.indexOf("===")
            let list = [], seen = {}
            pg.wifiOn = (out[0] || "").indexOf("enabled") !== -1
            pg.wifiDev = false; pg.eth = ""; pg.cur = ""; pg.ethIf = ""; pg.wifiIf = ""
            for (const l of out.slice(1, i)) {
                const f = l.split(":")
                if (f[1] === "wifi") { pg.wifiDev = true; pg.wifiIf = f[0]; if (f[2] === "connected") pg.cur = f.slice(3).join(":") }
                if (f[1] === "ethernet") { pg.ethIf = f[0]; if (f[2] === "connected") pg.eth = f.slice(3).join(":") }
            }
            for (const l of out.slice(i + 1, j)) {
                const f = l.split(":"), ssid = f.slice(3).join(":").replace(/\\:/g, ":")
                if (!ssid || seen[ssid]) continue
                seen[ssid] = true
                list.push({ ssid: ssid, signal: +f[1], secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*" })
            }
            list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal))
            pg.nets = list
            let sv = []
            for (const l of out.slice(j + 1)) { const f = l.split(":"); if (f[f.length - 1] === "802-11-wireless") sv.push(f.slice(0, -1).join(":").replace(/\\:/g, ":")) }
            pg.saved = sv
            pg.scanning = false
        })
        Sys.q("dev=$(nmcli -t -f DEVICE,STATE dev | grep ':connected$' | grep -v '^lo:' | head -n1 | cut -d: -f1); [ -n \"$dev\" ] && { echo \"DEV:$dev\"; nmcli -t -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,GENERAL.HWADDR,GENERAL.CONNECTION dev show \"$dev\"; }", out => {
            pg.info = out
            pg.actIf = pg.infoVal("DEV")
            pg.conName = pg.infoVal("GENERAL.CONNECTION")
        })
    }
    function infoVal(key) { for (const l of info) if (l.startsWith(key + ":") || l.startsWith(key + "[")) return l.substring(l.indexOf(":") + 1).replace(/\\:/g, ":"); return "—" }
    function dnsList() { const r = []; for (const l of info) if (l.startsWith("IP4.DNS")) r.push(l.substring(l.indexOf(":") + 1)); return r.length ? r.join(", ") : "—" }
    function isSaved(ssid) { return saved.indexOf(ssid) !== -1 }
    function fail(ssid, wasSaved, o) {
        const t = o.join(" ")
        if (!wasSaved) Sys.query(["nmcli", "con", "delete", "id", ssid], () => {})
        if (/secrets|password|802-1x|Passwort|No suitable/i.test(t)) Sys.toast("Неверный пароль для «" + ssid + "»")
        else if (/not found|No network/i.test(t)) Sys.toast("Сеть «" + ssid + "» не найдена — она вне зоны действия")
        else Sys.toast("Не удалось подключиться к «" + ssid + "»")
    }
    function connect(ssid, secure, pw, hidden) {
        busy = true
        const was = isSaved(ssid)
        let cmd = ["nmcli", "--wait", "25", "dev", "wifi", "connect", ssid]
        if (!was && secure && pw) cmd = cmd.concat(["password", pw])
        if (hidden) cmd = cmd.concat(["hidden", "yes"])
        if (pg.wifiIf) cmd = cmd.concat(["ifname", pg.wifiIf])
        Sys.query(cmd, (o, code) => {
            pg.busy = false
            if (code === 0) { pg.ask = ""; Sys.toast("Подключено к «" + ssid + "»") } else pg.fail(ssid, was, o)
            pg.refresh()
        })
    }
    function disconnectWifi() { if (!wifiIf) return; Sys.query(["nmcli", "dev", "disconnect", wifiIf], () => pg.refresh()) }
    function forget(name) { Sys.query(["nmcli", "con", "delete", "id", name], (o, c) => { if (c === 0) Sys.toast("Сеть «" + name + "» забыта"); pg.refresh() }) }
    function setDns(servers) {
        if (!conName || conName === "—") { Sys.toast("Нет активного подключения"); return }
        const args = servers === "" ? ["nmcli", "con", "mod", conName, "ipv4.ignore-auto-dns", "no", "ipv4.dns", ""] : ["nmcli", "con", "mod", conName, "ipv4.ignore-auto-dns", "yes", "ipv4.dns", servers]
        Sys.query(args, (o, c) => { if (c === 0) Sys.query(["nmcli", "con", "up", conName], () => { Sys.toast("DNS изменён"); pg.refresh() }); else Sys.toast("Не удалось изменить DNS") })
    }
    function setStatic(ip, gw) {
        if (!conName || conName === "—") return
        Sys.query(["nmcli", "con", "mod", conName, "ipv4.method", "manual", "ipv4.addresses", ip, "ipv4.gateway", gw], (o, c) => {
            if (c === 0) Sys.query(["nmcli", "con", "up", conName], () => { Sys.toast("Статический IP применён"); pg.refresh() }); else Sys.toast("Проверьте адрес (пример: 192.168.1.50/24)")
        })
    }
    function setDhcp() {
        if (!conName || conName === "—") return
        Sys.query(["nmcli", "con", "mod", conName, "ipv4.method", "auto", "ipv4.addresses", "", "ipv4.gateway", ""], (o, c) => Sys.query(["nmcli", "con", "up", conName], () => { Sys.toast("Адрес получается автоматически"); pg.refresh() }))
    }
    Component.onCompleted: refresh()
    Timer { interval: 12000; running: true; repeat: true; onTriggered: if (!pg.busy) pg.refresh() }

    // ---------- главная ----------
    Group {
        visible: pg.sub === ""
        SRow {
            first: true; icon: "wifi"; iconBg: "#0a84ff"; title: "Wi-Fi"
            sub: !pg.wifiDev ? "Адаптер Wi-Fi не найден" : (pg.cur !== "" ? "Подключено: " + pg.cur : (pg.wifiOn ? "Не подключено" : "Выключено"))
            clickable: pg.wifiDev; chevron: pg.wifiDev
            onClicked: pg.sub = "wifi"
        }
        SRow {
            icon: "ethernet"; iconBg: "#8e8e93"; title: "Кабель (Ethernet)"
            sub: pg.eth !== "" ? "Подключено: " + pg.eth : (pg.ethIf !== "" ? "Кабель не подключён" : "Сетевая карта не найдена")
            chevron: false
            Rectangle { visible: pg.eth !== ""; width: 20; height: 20; radius: 10; color: Theme.green; anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity { running: pg.eth !== ""; loops: Animation.Infinite; NumberAnimation { to: 0.55; duration: 1100; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine } } }
            Rectangle { visible: pg.eth === ""; width: 14; height: 14; radius: 7; color: "transparent"; border.width: 2; border.color: Theme.faint; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Group {
        visible: pg.sub === ""
        title: "ⓘ  Сведения о подключении"
        Repeater {
            model: [
                { t: "IP-адрес", k: "IP4.ADDRESS", ic: "ip", c: "#2f6bff" },
                { t: "Шлюз", k: "IP4.GATEWAY", ic: "router", c: "#8e5cf0" },
                { t: "DNS", k: "DNS", ic: "dns", c: "#1fb5a8" },
                { t: "MAC-адрес", k: "GENERAL.HWADDR", ic: "chip", c: "#ff9f0a" }
            ]
            SRow {
                id: ir
                required property var modelData
                required property int index
                readonly property string val: modelData.k === "DNS" ? pg.dnsList() : pg.infoVal(modelData.k)
                first: index === 0
                icon: modelData.ic; iconBg: modelData.c; title: modelData.t
                Text { text: ir.val; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                CopyBtn { value: ir.val; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        SRow {
            icon: "settings"; iconBg: "#8e8e93"; title: "Расширенные настройки сети"; sub: "Статический IP, VPN, прокси"
            clickable: true; chevron: true; onClicked: pg.sub = "adv"
        }
    }

    // ---------- Wi-Fi ----------
    Row {
        visible: pg.sub === "wifi" || pg.sub === "adv"; spacing: 10
        Btn { text: "‹  Назад"; onClicked: { pg.sub = ""; pg.ask = "" } }
        Btn { visible: pg.sub === "wifi"; text: "Обновить список"; busy: pg.scanning; onClicked: pg.refresh() }
    }
    Group {
        visible: pg.sub === "wifi"
        SRow {
            first: true; icon: "wifi"; iconBg: "#0a84ff"; title: "Wi-Fi"
            sub: pg.wifiOn ? (pg.cur !== "" ? "Подключено: " + pg.cur : "Не подключено") : "Выключено"
            Toggle { on: pg.wifiOn; onToggled: { pg.wifiOn = !pg.wifiOn; Sys.query(["nmcli", "radio", "wifi", pg.wifiOn ? "on" : "off"], () => pg.refresh()) } }
        }
        SRow {
            visible: pg.cur !== ""
            title: pg.cur; sub: "Текущая сеть"
            Btn { text: "Отключиться"; onClicked: pg.disconnectWifi() }
            Btn { text: "Забыть"; danger: true; onClicked: pg.forget(pg.cur) }
        }
    }
    Group {
        visible: pg.sub === "wifi" && pg.wifiOn
        title: "Доступные сети"
        Repeater {
            model: pg.nets
            Item {
                id: n
                required property var modelData
                required property int index
                readonly property bool asking: pg.ask === modelData.ssid
                width: parent.width; height: asking ? 128 : 56
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                clip: true
                SRow {
                    first: n.index === 0; width: parent.width; height: 56
                    title: n.modelData.ssid
                    sub: n.modelData.active ? "Подключено" : (pg.isSaved(n.modelData.ssid) ? "Сохранена" : (n.modelData.secure ? "Защищена паролем" : "Открытая сеть"))
                    clickable: !n.modelData.active
                    onClicked: {
                        if (n.modelData.secure && !pg.isSaved(n.modelData.ssid)) pg.ask = n.asking ? "" : n.modelData.ssid
                        else pg.connect(n.modelData.ssid, n.modelData.secure, "", false)
                    }
                    Row {
                        spacing: 3; anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: 4; Rectangle { required property int index; width: 4; height: 6 + index * 4; radius: 1.5; anchors.bottom: parent.bottom; color: n.modelData.signal > index * 25 ? Theme.fg : "#33ffffff" } }
                    }
                    Text { text: n.modelData.active ? "✓" : (n.modelData.secure ? "🔒" : ""); color: Theme.accent; font.pixelSize: 15 }
                }
                Row {
                    visible: n.asking
                    x: 20; y: 66; spacing: 10
                    Field { id: pw; width: 320; password: true; placeholder: "Пароль сети"; onAccepted: if (text.length >= 8) pg.connect(n.modelData.ssid, true, text, false) }
                    Btn { text: "Подключиться"; primary: true; busy: pg.busy; disabled: pw.text.length < 8; onClicked: pg.connect(n.modelData.ssid, true, pw.text, false) }
                    Btn { text: "Отмена"; onClicked: pg.ask = "" }
                }
            }
        }
        SRow { visible: pg.nets.length === 0; first: true; title: pg.scanning ? "Поиск сетей…" : "Сети не найдены"; sub: "Поиск продолжается автоматически" }
    }
    Group {
        visible: pg.sub === "wifi" && pg.saved.length > 0
        title: "Сохранённые сети"
        Repeater {
            model: pg.saved
            SRow {
                required property string modelData
                required property int index
                first: index === 0; title: modelData
                Btn { visible: modelData !== pg.cur; text: "Подключить"; onClicked: pg.connect(modelData, true, "", false) }
                Btn { text: "Забыть"; danger: true; onClicked: pg.forget(modelData) }
            }
        }
    }
    Group {
        visible: pg.sub === "wifi" && pg.wifiOn
        title: "Скрытая сеть"
        footer: "Если сеть не показывается в списке — введите её имя и пароль вручную."
        SRow {
            first: true; title: "Подключиться к скрытой сети"
            Field { id: hs; width: 170; placeholder: "Имя сети" }
            Field { id: hp; width: 150; password: true; placeholder: "Пароль" }
            Btn { text: "Подключить"; primary: true; busy: pg.busy; disabled: hs.text === ""; onClicked: pg.connect(hs.text, hp.text !== "", hp.text, true) }
        }
    }

    // ---------- расширенные ----------
    Group {
        visible: pg.sub === "adv"
        title: "DNS"
        footer: "Текущее подключение: " + (pg.conName !== "—" ? pg.conName : "нет")
        SRow {
            first: true; icon: "dns"; iconBg: "#1fb5a8"; title: "Серверы DNS"; sub: pg.dnsList()
            Pick {
                width: 220; model: ["Автоматически", "Cloudflare (1.1.1.1)", "Google (8.8.8.8)", "Quad9 (9.9.9.9)", "AdGuard (94.140.14.14)"]
                placeholder: "Выбрать"
                onPicked: i => pg.setDns(["", "1.1.1.1,1.0.0.1", "8.8.8.8,8.8.4.4", "9.9.9.9,149.112.112.112", "94.140.14.14,94.140.15.15"][i])
            }
        }
    }
    Group {
        visible: pg.sub === "adv"
        title: "Статический IP"
        footer: "Пример: 192.168.1.50/24 и шлюз 192.168.1.1. Верните «Автоматически», если что-то пошло не так."
        SRow {
            first: true; icon: "ip"; iconBg: "#2f6bff"; title: "Адрес и шлюз"
            Field { id: sip; width: 160; placeholder: "192.168.1.50/24" }
            Field { id: sgw; width: 130; placeholder: "шлюз" }
            Btn { text: "Применить"; primary: true; disabled: sip.text === "" || sgw.text === ""; onClicked: pg.setStatic(sip.text, sgw.text) }
        }
        SRow { title: "Получать адрес автоматически (DHCP)"; Btn { text: "Включить"; onClicked: pg.setDhcp() } }
    }
    Group {
        visible: pg.sub === "adv"
        title: "VPN и прокси"
        SRow { first: true; icon: "shield"; iconBg: "#30d158"; title: "Настроить VPN"; sub: "Импорт WireGuard и OpenVPN в терминале (nmtui)"; clickable: true; chevron: true; onClicked: Sys.terminal("nmtui") }
    }
}
