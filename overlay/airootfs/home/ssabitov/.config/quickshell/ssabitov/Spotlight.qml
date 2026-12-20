// =====================================================================
//  Поиск Ssabitov (Win+Пробел / Win+S): приложения, файлы, настройки,
//  калькулятор прямо в строке, конвертер единиц и валют, поиск в интернете
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

Overlay {
    id: sp
    t: Os.panel === "spotlight" ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.reduceMotion ? 1 : 200; easing.type: Easing.OutCubic } }
    ns: "ssabitov-spotlight"
    exclusiveKeys: true
    dim: true

    property string query: ""
    property int sel: 0
    property var files: []
    readonly property var results: build(query, files, rates)
    onTChanged: if (t > 0.5 && !input.activeFocus) input.forceActiveFocus()
    Connections {
        target: Os
        function onPanelChanged() {
            if (Os.panel === "spotlight") { input.text = ""; sp.sel = 0; sp.files = []; input.forceActiveFocus(); sp.loadRates() }
        }
    }

    // ---------- калькулятор: собственный разбор выражения (никакого eval) ----------
    function calc(src) {
        let s = src.replace(/\s+/g, "").replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/").replace(/:/g, "/").toLowerCase()
        s = s.replace(/^=/, "")
        if (!/[-+*/^%()]|sqrt|sin|cos|tan|log|ln|abs|pi|π/.test(s) || !/\d/.test(s) && !/pi|π/.test(s)) return null
        if (/^-?\d+(\.\d+)?$/.test(s)) return null
        let i = 0
        const peek = () => s[i]
        const fns = { sqrt: Math.sqrt, sin: x => Math.sin(x * Math.PI / 180), cos: x => Math.cos(x * Math.PI / 180), tan: x => Math.tan(x * Math.PI / 180), log: Math.log10, ln: Math.log, abs: Math.abs, корень: Math.sqrt }
        function num() {
            if (s.startsWith("pi", i)) { i += 2; return Math.PI }
            if (s[i] === "π") { i++; return Math.PI }
            if (s[i] === "e" && !/[a-z]/.test(s[i + 1] || "")) { i++; return Math.E }
            for (const f in fns) if (s.startsWith(f, i)) { i += f.length; return fns[f](atom()) }
            const m = /^\d*\.?\d+(e[-+]?\d+)?/.exec(s.slice(i))
            if (!m) throw "bad"
            i += m[0].length
            return parseFloat(m[0])
        }
        function atom() {
            if (peek() === "(") { i++; const v = expr(); if (peek() !== ")") throw "bad"; i++; return v }
            if (peek() === "-") { i++; return -atom() }
            if (peek() === "+") { i++; return atom() }
            return num()
        }
        function power() {
            let v = atom()
            if (peek() === "%") { i++; v = v / 100 }
            if (peek() === "^") { i++; v = Math.pow(v, power()) }
            return v
        }
        function term() {
            let v = power()
            while (peek() === "*" || peek() === "/" || peek() === "(") {
                const o = peek()
                if (o === "(") { v *= power(); continue }
                i++
                const r = power()
                v = o === "*" ? v * r : v / r
            }
            return v
        }
        function expr() {
            let v = term()
            while (peek() === "+" || peek() === "-") {
                const o = s[i++]
                const start = i
                let r = term()
                // «200 + 15%» → 230, как на калькуляторе телефона
                if (s[i - 1] === "%" && /^[\d.]+%$/.test(s.slice(start, i))) r = v * r
                v = o === "+" ? v + r : v - r
            }
            return v
        }
        try {
            const v = expr()
            if (i !== s.length || !isFinite(v)) return null
            return v
        } catch (e) { return null }
    }
    function fmt(v) {
        if (Math.abs(v) >= 1e15 || (Math.abs(v) < 1e-6 && v !== 0)) return v.toExponential(6).replace(/\.?0+e/, "e")
        let r = (Math.round(v * 1e10) / 1e10).toString()
        const p = r.split(".")
        p[0] = p[0].replace(/\B(?=(\d{3})+(?!\d))/g, " ")
        return p.join(",")
    }

    // ---------- единицы и валюты ----------
    readonly property var units: ({
        // длина (в метрах)
        "мм": ["len", 0.001, "мм"], "mm": ["len", 0.001, "мм"], "см": ["len", 0.01, "см"], "cm": ["len", 0.01, "см"],
        "м": ["len", 1, "м"], "m": ["len", 1, "м"], "метр": ["len", 1, "м"], "метров": ["len", 1, "м"],
        "км": ["len", 1000, "км"], "km": ["len", 1000, "км"], "километров": ["len", 1000, "км"],
        "миля": ["len", 1609.344, "миль"], "мили": ["len", 1609.344, "миль"], "миль": ["len", 1609.344, "миль"], "милях": ["len", 1609.344, "миль"], "mi": ["len", 1609.344, "миль"], "mile": ["len", 1609.344, "миль"], "miles": ["len", 1609.344, "миль"],
        "фут": ["len", 0.3048, "футов"], "футов": ["len", 0.3048, "футов"], "ft": ["len", 0.3048, "футов"], "feet": ["len", 0.3048, "футов"],
        "дюйм": ["len", 0.0254, "дюймов"], "дюймов": ["len", 0.0254, "дюймов"], "дюймах": ["len", 0.0254, "дюймов"], "in": ["len", 0.0254, "дюймов"], "inch": ["len", 0.0254, "дюймов"],
        "ярд": ["len", 0.9144, "ярдов"], "yd": ["len", 0.9144, "ярдов"],
        // масса (в кг)
        "г": ["mass", 0.001, "г"], "g": ["mass", 0.001, "г"], "грамм": ["mass", 0.001, "г"], "кг": ["mass", 1, "кг"], "kg": ["mass", 1, "кг"],
        "т": ["mass", 1000, "т"], "тонн": ["mass", 1000, "т"], "t": ["mass", 1000, "т"],
        "фунт": ["mass", 0.45359237, "фунтов"], "фунтов": ["mass", 0.45359237, "фунтов"], "фунтах": ["mass", 0.45359237, "фунтов"], "lb": ["mass", 0.45359237, "фунтов"], "lbs": ["mass", 0.45359237, "фунтов"],
        "унция": ["mass", 0.028349523, "унций"], "унций": ["mass", 0.028349523, "унций"], "oz": ["mass", 0.028349523, "унций"],
        // объём (в литрах)
        "мл": ["vol", 0.001, "мл"], "ml": ["vol", 0.001, "мл"], "л": ["vol", 1, "л"], "l": ["vol", 1, "л"], "литр": ["vol", 1, "л"], "литров": ["vol", 1, "л"],
        "галлон": ["vol", 3.785411784, "галлонов"], "галлонов": ["vol", 3.785411784, "галлонов"], "gal": ["vol", 3.785411784, "галлонов"],
        // скорость (м/с)
        "км/ч": ["spd", 1 / 3.6, "км/ч"], "kmh": ["spd", 1 / 3.6, "км/ч"], "km/h": ["spd", 1 / 3.6, "км/ч"],
        "м/с": ["spd", 1, "м/с"], "m/s": ["spd", 1, "м/с"], "mph": ["spd", 0.44704, "миль/ч"], "миль/ч": ["spd", 0.44704, "миль/ч"],
        // данные (байты)
        "б": ["data", 1, "Б"], "b": ["data", 1, "Б"], "кб": ["data", 1024, "КБ"], "kb": ["data", 1024, "КБ"], "мб": ["data", 1048576, "МБ"], "mb": ["data", 1048576, "МБ"],
        "гб": ["data", 1073741824, "ГБ"], "gb": ["data", 1073741824, "ГБ"], "тб": ["data", 1099511627776, "ТБ"], "tb": ["data", 1099511627776, "ТБ"],
        // время (сек)
        "сек": ["time", 1, "сек"], "s": ["time", 1, "сек"], "мин": ["time", 60, "мин"], "min": ["time", 60, "мин"], "ч": ["time", 3600, "ч"], "час": ["time", 3600, "ч"], "часов": ["time", 3600, "ч"], "h": ["time", 3600, "ч"],
        "день": ["time", 86400, "дн."], "дней": ["time", 86400, "дн."], "дня": ["time", 86400, "дн."], "сутки": ["time", 86400, "дн."], "d": ["time", 86400, "дн."],
        "неделя": ["time", 604800, "нед."], "недель": ["time", 604800, "нед."], "год": ["time", 31557600, "лет"], "лет": ["time", 31557600, "лет"],
        // температура — отдельно
        "c": ["temp", 0, "°C"], "°c": ["temp", 0, "°C"], "с": ["temp", 0, "°C"], "°с": ["temp", 0, "°C"], "цельсия": ["temp", 0, "°C"],
        "f": ["temp", 1, "°F"], "°f": ["temp", 1, "°F"], "фаренгейта": ["temp", 1, "°F"], "k": ["temp", 2, "K"], "кельвин": ["temp", 2, "K"]
    })
    readonly property var cur: ({
        "usd": "USD", "$": "USD", "доллар": "USD", "доллара": "USD", "долларов": "USD", "долларах": "USD", "dollar": "USD",
        "eur": "EUR", "€": "EUR", "евро": "EUR",
        "kzt": "KZT", "₸": "KZT", "тг": "KZT", "тенге": "KZT",
        "rub": "RUB", "₽": "RUB", "руб": "RUB", "рубль": "RUB", "рубля": "RUB", "рублей": "RUB", "рублях": "RUB",
        "cny": "CNY", "юань": "CNY", "юаней": "CNY", "юанях": "CNY", "¥": "CNY",
        "gbp": "GBP", "£": "GBP", "фунт стерлингов": "GBP",
        "try": "TRY", "лира": "TRY", "лир": "TRY", "uzs": "UZS", "сум": "UZS", "сумов": "UZS", "kgs": "KGS", "сом": "KGS", "сомов": "KGS",
        "jpy": "JPY", "иена": "JPY", "иен": "JPY", "krw": "KRW", "вон": "KRW", "aed": "AED", "дирхам": "AED"
    })
    property var rates: null           // курс к 1 USD
    property real ratesAt: 0
    property bool ratesBusy: false
    function loadRates() {
        if (ratesBusy || (rates && Date.now() - ratesAt < 3600000)) return
        ratesBusy = true
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            sp.ratesBusy = false
            try { const j = JSON.parse(x.responseText); if (j && j.rates) { sp.rates = j.rates; sp.ratesAt = Date.now() } } catch (e) {}
        }
        x.open("GET", "https://open.er-api.com/v6/latest/USD")
        x.send()
    }
    function convert(q) {
        const m = /^\s*(-?[\d\s]*[.,]?\d+)\s*([^\d\s][^\s]*?|фунт стерлингов)\s+(?:в|во|to|in|->|=)\s+([^\s]+)\s*$/i.exec(q.toLowerCase())
        if (!m) return null
        const v = parseFloat(m[1].replace(/\s/g, "").replace(",", "."))
        if (!isFinite(v)) return null
        const a = m[2], b = m[3]
        if (cur[a] && cur[b]) {
            if (!rates) return { title: "Загружаю курс валют…", sub: "Нужен интернет", copy: "" }
            const r = v / rates[cur[a]] * rates[cur[b]]
            return { title: fmt(Math.round(r * 100) / 100) + " " + cur[b], sub: fmt(v) + " " + cur[a] + " · курс open.er-api.com", copy: (Math.round(r * 100) / 100).toString() }
        }
        const ua = units[a], ub = units[b]
        if (!ua || !ub || ua[0] !== ub[0]) return null
        let r
        if (ua[0] === "temp") {
            const c = ua[1] === 0 ? v : ua[1] === 1 ? (v - 32) * 5 / 9 : v - 273.15
            r = ub[1] === 0 ? c : ub[1] === 1 ? c * 9 / 5 + 32 : c + 273.15
        } else r = v * ua[1] / ub[1]
        r = Math.round(r * 10000) / 10000
        return { title: fmt(r) + " " + ub[2], sub: fmt(v) + " " + ua[2], copy: r.toString() }
    }

    // ---------- что ещё можно найти ----------
    readonly property var pages: [
        ["wifi", "Wi-Fi и сеть", "wifi интернет вайфай сеть ip"], ["bt", "Bluetooth", "блютуз наушники колонка"], ["sound", "Звук", "громкость микрофон"],
        ["display", "Экран", "разрешение масштаб яркость ночной"], ["appearance", "Внешний вид и обои", "тема обои видео карусель акцент"],
        ["desktop", "Рабочий стол и Dock", "док панель"], ["notif", "Уведомления", "не беспокоить"], ["energy", "Аккумулятор и питание", "батарея сон"],
        ["user", "Пользователь", "пароль имя аккаунт"], ["lang", "Язык и регион", "язык раскладка"], ["time", "Дата и время", "время часовой пояс"],
        ["security", "Безопасность, Face ID и шифрование", "лицо face id файрвол шифрование блокировка"], ["keyboard", "Клавиатура", "клавиатура"],
        ["mouse", "Мышь и тачпад", "мышь тачпад жесты touchpad"], ["shortcuts", "Горячие клавиши", "сочетания клавиши"], ["games", "Игры", "игровой режим steam fps"],
        ["storage", "Память и диск", "место очистка"], ["updates", "Обновления", "обновить"], ["about", "О системе", "версия"]
    ]
    readonly property var actions: [
        ["Заблокировать экран", "lock блокировка", () => Os.run(["ssabitov-shell", "lock"]), "lock"],
        ["Снимок экрана", "скриншот screenshot принтскрин", () => Os.run(["ssabitov-shot", "full"]), "camera"],
        ["Снимок области с пометками", "скриншот ножницы область", () => Os.run(["ssabitov-shot", "edit"]), "camera"],
        ["История буфера обмена", "буфер обмена clipboard копировать", () => Os.show("clipboard"), "grid"],
        [Os.gameMode ? "Выключить игровой режим" : "Включить игровой режим", "игровой режим игры fps game", () => Os.setGameMode(!Os.gameMode), "gamepad"],
        ["Сменить обои", "обои wallpaper", () => Os.show("wall"), "image"],
        ["Пункт управления", "wifi звук яркость", () => Os.show("cc"), "cc"],
        ["Выключить компьютер", "выключение shutdown power", () => Os.run(["systemctl", "poweroff"]), "power"],
        ["Перезагрузить", "перезагрузка reboot", () => Os.run(["systemctl", "reboot"]), "refresh"]
    ]
    function score(name, extra, q) {
        const n = name.toLowerCase()
        if (n === q) return 100
        if (n.startsWith(q)) return 80
        if (n.split(/[\s-]/).some(w => w.startsWith(q))) return 60
        if (n.indexOf(q) !== -1) return 40
        if (extra && extra.indexOf(q) !== -1) return 25
        return 0
    }
    function build(qq, fl, rt) {
        const q = qq.trim().toLowerCase()
        if (q === "") return []
        let r = []
        const c = calc(qq)
        if (c !== null) r.push({ kind: "calc", title: "= " + fmt(c), sub: qq.trim() + " — Enter скопирует ответ", copy: (Math.round(c * 1e10) / 1e10).toString(), icon: "calc" })
        const cv = convert(qq)
        if (cv) r.push({ kind: "calc", title: cv.title, sub: cv.sub, copy: cv.copy, icon: "convert" })
        let apps = []
        for (const a of Os.allApps) {
            if (a.hidden || (a.liveOnly && !Os.isLive)) continue
            const sc = score(a.name, a.kw || "", q)
            if (sc > 0) apps.push({ kind: "app", title: a.name, sub: a.ext ? "Программа" : "Приложение Ssabitov", app: a, s: sc + (a.ext ? 0 : 5) })
        }
        apps.sort((x, y) => y.s - x.s)
        r = r.concat(apps.slice(0, 6))
        let st = []
        for (const p of pages) { const sc = score(p[1], p[2], q); if (sc > 0) st.push({ kind: "page", title: p[1], sub: "Настройки", page: p[0], s: sc }) }
        st.sort((x, y) => y.s - x.s)
        r = r.concat(st.slice(0, 3))
        let ac = []
        for (const a of actions) { const sc = score(a[0], a[1], q); if (sc > 0) ac.push({ kind: "action", title: a[0], sub: "Действие", fn: a[2], icon: a[3], s: sc }) }
        ac.sort((x, y) => y.s - x.s)
        r = r.concat(ac.slice(0, 3))
        for (const f of fl.slice(0, 8)) {
            const name = f.replace(/\/$/, "").split("/").pop()
            r.push({ kind: "file", title: name, sub: f.replace(Os.home, "~").replace(/\/[^/]*$/, "") || "~", path: f, dir: f.endsWith("/") })
        }
        r.push({ kind: "web", title: "Искать «" + qq.trim() + "» в интернете", sub: "Google · откроется в Light", q: qq.trim() })
        return r
    }
    function open(it) {
        if (!it) return
        if (it.kind === "calc") { if (it.copy !== "") { Os.run(["wl-copy", it.copy]); Os.toast("Скопировано: " + it.copy) }; Os.close(); return }
        if (it.kind === "app") { Os.launch(it.app); return }
        if (it.kind === "page") { Os.close(); Os.run(["ssabitov-settings", it.page]); return }
        if (it.kind === "action") { Os.close(); it.fn(); return }
        if (it.kind === "file") { Os.close(); Os.run(["ssabitov-open", it.path.replace(/\/$/, "")]); return }
        if (it.kind === "web") { Os.close(); Os.run(["ssabitov-browser", "https://www.google.com/search?q=" + encodeURIComponent(it.q)]) }
    }

    // ---------- поиск файлов (в фоне, с задержкой, только в домашней папке) ----------
    Timer { id: fileT; interval: 220; onTriggered: { finder.running = false; finder.acc = []; if (sp.query.trim().length >= 2) finder.running = true } }
    Process {
        id: finder
        property var acc: []
        command: ["sh", "-c", 'q=$(printf "%s" "$1" | sed "s/[][*?\\\\]/\\\\&/g"); find "$HOME" -mindepth 1 -maxdepth 6 \\( -name ".*" -o -name node_modules -o -name __pycache__ \\) -prune -o \\( -type d -iname "*$q*" -printf "%p/\\n" \\) -o \\( -iname "*$q*" -print \\) 2>/dev/null | head -n 20', "sh", sp.query.trim()]
        stdout: SplitParser { onRead: data => finder.acc.push(data) }
        onExited: sp.files = finder.acc.slice()
    }

    // ---------- окно ----------
    Glass {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.2) - 12 * (1 - sp.t)
        width: Math.min(700, parent.width - 40)
        height: 66 + (sp.results.length > 0 ? Math.min(list.contentHeight, parent.height * 0.5) + 14 : 0)
        Behavior on height { NumberAnimation { duration: Theme.reduceMotion ? 1 : 160; easing.type: Easing.OutCubic } }
        radius: 22
        opacity: sp.t
        scale: 0.96 + 0.04 * sp.t
        MouseArea { anchors.fill: parent }
        Item {
            id: head
            width: parent.width; height: 66
            Image { x: 22; anchors.verticalCenter: parent.verticalCenter; source: Theme.icon("search"); sourceSize: Qt.size(48, 48); width: 22; height: 22; opacity: 0.8 }
            TextInput {
                id: input
                x: 58; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter
                color: Theme.fg; font.family: Theme.font; font.pixelSize: 22; font.weight: Font.Medium
                selectionColor: Theme.accent; selectedTextColor: "white"; clip: true
                onTextChanged: { sp.query = text; sp.sel = 0; fileT.restart() }
                Keys.onEscapePressed: { if (text !== "") text = ""; else Os.close() }
                Keys.onReturnPressed: sp.open(sp.results[sp.sel])
                Keys.onEnterPressed: sp.open(sp.results[sp.sel])
                Keys.onUpPressed: sp.sel = Math.max(0, sp.sel - 1)
                Keys.onDownPressed: sp.sel = Math.min(sp.results.length - 1, sp.sel + 1)
                Keys.onTabPressed: sp.sel = (sp.sel + 1) % Math.max(1, sp.results.length)
            }
            Text {
                x: 58; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""
                text: "Поиск: приложения, файлы, 2+2*5, 100 usd в тенге…"
                color: Theme.faint; font.family: Theme.font; font.pixelSize: 20
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep; visible: sp.results.length > 0 }
        }
        ListView {
            id: list
            anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 7 }
            clip: true
            model: sp.results
            currentIndex: sp.sel
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: Theme.reduceMotion ? 0 : 90
            highlight: Rectangle { radius: 12; color: Theme.accent }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool cur: index === sp.sel
                readonly property bool newGroup: index === 0 || sp.results[index - 1].kind !== modelData.kind
                width: list.width; height: modelData.kind === "calc" ? 60 : 46
                Item {
                    anchors.bottom: parent.bottom; width: parent.width; height: row.modelData.kind === "calc" ? 60 : 46
                    // значок
                    Item {
                        id: ic; x: 10; width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                        AppIcon {
                            visible: row.modelData.kind === "app"; anchors.fill: parent; size: 30
                            icon: row.modelData.app ? row.modelData.app.icon : ""; logo: !!(row.modelData.app && row.modelData.app.logo); label: row.modelData.title
                        }
                        Rectangle {
                            visible: row.modelData.kind !== "app"
                            anchors.fill: parent; radius: 8
                            color: row.cur ? "#33ffffff" : ({ calc: "#ff9f0a", page: "#8e8e93", action: "#5e5ce6", file: "#0a84ff", web: "#30d158" })[row.modelData.kind] || "#8e8e93"
                            Text {
                                anchors.centerIn: parent; color: "white"; font.family: Theme.font; font.weight: Font.Bold
                                font.pixelSize: row.modelData.kind === "calc" ? 17 : 14
                                text: row.modelData.kind === "calc" ? (row.modelData.icon === "convert" ? "⇄" : "=")
                                    : row.modelData.kind === "web" ? "↗" : row.modelData.kind === "file" ? (row.modelData.dir ? "▣" : "▤") : ""
                            }
                            Image {
                                anchors.centerIn: parent; width: 17; height: 17; sourceSize: Qt.size(36, 36)
                                visible: row.modelData.kind === "page" || row.modelData.kind === "action"
                                source: row.modelData.kind === "page" ? Theme.iconW("settings") : row.modelData.kind === "action" ? Theme.iconW(row.modelData.icon || "command") : ""
                            }
                        }
                    }
                    Column {
                        anchors.left: ic.right; anchors.leftMargin: 12; anchors.right: kind.left; anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width; elide: Text.ElideRight; text: row.modelData.title
                            color: row.cur ? "white" : Theme.fg; font.family: row.modelData.kind === "calc" ? Theme.mono : Theme.font
                            font.pixelSize: row.modelData.kind === "calc" ? 22 : 14; font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width; elide: Text.ElideMiddle; text: row.modelData.sub
                            color: row.cur ? "#d9ffffff" : Theme.dim; font.family: Theme.font; font.pixelSize: 11
                        }
                    }
                    Text {
                        id: kind
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        text: row.cur ? "Enter ↵" : ""
                        color: "#ccffffff"; font.family: Theme.font; font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true
                        onEntered: sp.sel = row.index
                        onClicked: sp.open(row.modelData)
                    }
                }
            }
        }
    }
}
