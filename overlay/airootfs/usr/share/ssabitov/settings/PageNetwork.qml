import QtQuick

Page {
    id: pg
    title: "Wi-Fi и сеть"
    subtitle: "Подключение к интернету, сети Wi-Fi и сведения о соединении"
    property bool wifiOn: true
    property bool wifiDev: false
    property string eth: ""
    property string cur: ""
    property var nets: []
    property var info: []
    property string ask: ""
    property bool busy: false
    function refresh() {
        Sys.q("nmcli -t -f WIFI g; nmcli -t -f TYPE,STATE,CONNECTION dev; echo ---; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto", out => {
            let i = out.indexOf("---"), list = [], seen = {}
            pg.wifiOn = (out[0] || "").indexOf("enabled") !== -1
            pg.wifiDev = false; pg.eth = ""; pg.cur = ""
            for (const l of out.slice(1, i)) {
                const f = l.split(":")
                if (f[0] === "wifi") { pg.wifiDev = true; if (f[1] === "connected") pg.cur = f.slice(2).join(":") }
                if (f[0] === "ethernet" && f[1] === "connected") pg.eth = f.slice(2).join(":")
            }
            for (const l of out.slice(i + 1)) {
                const f = l.split(":"), ssid = f.slice(3).join(":").replace(/\\:/g, ":")
                if (!ssid || seen[ssid]) continue
                seen[ssid] = true
                list.push({ ssid: ssid, signal: +f[1], secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*" })
            }
            list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal))
            pg.nets = list
        })
        Sys.q("dev=$(nmcli -t -f DEVICE,STATE dev | grep ':connected' | head -n1 | cut -d: -f1); [ -n \"$dev\" ] && nmcli -t -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,GENERAL.HWADDR,GENERAL.TYPE dev show \"$dev\"", out => pg.info = out)
    }
    function connect(ssid, secure, pw) {
        busy = true
        Sys.query(secure ? ["nmcli", "dev", "wifi", "connect", ssid, "password", pw] : ["nmcli", "dev", "wifi", "connect", ssid], (o, code) => {
            pg.busy = false
            if (code === 0) { pg.ask = ""; Sys.toast("Подключено к «" + ssid + "»") } else Sys.toast("Не удалось подключиться к «" + ssid + "». Проверьте пароль.")
            pg.refresh()
        })
    }
    function infoVal(key) { for (const l of info) if (l.startsWith(key)) return l.split(":").slice(1).join(":"); return "—" }
    Component.onCompleted: refresh()
    Timer { interval: 12000; running: true; repeat: true; onTriggered: pg.refresh() }

    Group {
        SRow {
            first: true; icon: "wifi"; title: "Wi-Fi"
            sub: !pg.wifiDev ? "Адаптер Wi-Fi не найден" : (pg.cur !== "" ? "Подключено: " + pg.cur : (pg.wifiOn ? "Не подключено" : "Выключено"))
            Toggle { visible: pg.wifiDev; on: pg.wifiOn; onToggled: { pg.wifiOn = !pg.wifiOn; Sys.query(["nmcli", "radio", "wifi", pg.wifiOn ? "on" : "off"], () => pg.refresh()) } }
        }
        SRow {
            icon: "disk"; iconBg: "#8e8e93"; title: "Кабель (Ethernet)"
            sub: pg.eth !== "" ? "Подключено: " + pg.eth : "Кабель не подключён"
            Text { text: pg.eth !== "" ? "●" : "○"; color: pg.eth !== "" ? Theme.green : Theme.faint; font.pixelSize: 14 }
        }
    }
    Group {
        visible: pg.wifiDev && pg.wifiOn
        title: "Доступные сети"
        Repeater {
            model: pg.nets
            Item {
                id: n
                required property var modelData
                required property int index
                readonly property bool asking: pg.ask === modelData.ssid
                width: parent.width; height: asking ? 96 : 46
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                clip: true
                SRow {
                    first: n.index === 0; width: parent.width; height: 46
                    title: n.modelData.ssid
                    sub: n.modelData.active ? "Подключено" : (n.modelData.secure ? "Защищена паролем" : "Открытая сеть")
                    clickable: !n.modelData.active
                    onClicked: { if (n.modelData.secure) pg.ask = n.asking ? "" : n.modelData.ssid; else pg.connect(n.modelData.ssid, false, "") }
                    Row {
                        spacing: 2; anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: 4; Rectangle { required property int index; width: 3; height: 4 + index * 3; radius: 1; anchors.bottom: parent.bottom; color: n.modelData.signal > index * 25 ? Theme.fg : Theme.stroke } }
                    }
                    Text { text: n.modelData.active ? "✓" : (n.modelData.secure ? "🔒" : ""); color: Theme.accent; font.pixelSize: 12 }
                }
                Row {
                    visible: n.asking
                    x: 16; y: 52; spacing: 8
                    Field { id: pw; width: 300; password: true; placeholder: "Пароль сети"; onAccepted: if (text.length >= 8) pg.connect(n.modelData.ssid, true, text) }
                    Btn { text: "Подключиться"; primary: true; busy: pg.busy; disabled: pw.text.length < 8; onClicked: pg.connect(n.modelData.ssid, true, pw.text) }
                    Btn { text: "Отмена"; onClicked: pg.ask = "" }
                }
            }
        }
        SRow { visible: pg.nets.length === 0; first: true; title: "Сети не найдены"; sub: "Поиск продолжается автоматически" }
    }
    Row {
        visible: pg.wifiDev && pg.wifiOn; spacing: 8
        Btn { text: "Обновить список"; onClicked: pg.refresh() }
        Btn { text: "Скрытая сеть…"; onClicked: Sys.terminal("nmtui-connect") }
    }
    Group {
        title: "Сведения о подключении"
        SRow { first: true; title: "IP-адрес"; Text { text: pg.infoVal("IP4.ADDRESS"); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
        SRow { title: "Шлюз"; Text { text: pg.infoVal("IP4.GATEWAY"); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
        SRow { title: "DNS"; Text { text: pg.infoVal("IP4.DNS"); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
        SRow { title: "MAC-адрес"; Text { text: pg.infoVal("GENERAL.HWADDR").replace(/\\/g, ""); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
        SRow { title: "Расширенные настройки сети"; sub: "Статический IP, VPN, прокси"; clickable: true; chevron: true; onClicked: Sys.terminal("nmtui") }
    }
}
