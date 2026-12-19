// =====================================================================
//  Ssabitov — «Часы»: мировое время, будильник, секундомер, таймер
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic
import QtMultimedia

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Часы"
        w0: 900; h0: 620
        bgColor: Theme.light ? "#e9edf7" : "#080c1a"
        cornerRad: 24

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property int tab: 0
            property var now: new Date()
            Timer { interval: root.tab === 2 && sw.running ? 33 : 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }

            // ---------- часовые пояса ----------
            readonly property var catalog: [
                ["Алматы", "Asia/Almaty"], ["Астана", "Asia/Almaty"], ["Шымкент", "Asia/Almaty"], ["Жаркент", "Asia/Almaty"], ["Караганда", "Asia/Almaty"],
                ["Актобе", "Asia/Aqtobe"], ["Атырау", "Asia/Atyrau"], ["Актау", "Asia/Aqtau"], ["Уральск", "Asia/Oral"], ["Костанай", "Asia/Qostanay"], ["Кызылорда", "Asia/Qyzylorda"],
                ["Бишкек", "Asia/Bishkek"], ["Ташкент", "Asia/Tashkent"], ["Душанбе", "Asia/Dushanbe"], ["Ашхабад", "Asia/Ashgabat"], ["Баку", "Asia/Baku"], ["Тбилиси", "Asia/Tbilisi"], ["Ереван", "Asia/Yerevan"],
                ["Москва", "Europe/Moscow"], ["Санкт-Петербург", "Europe/Moscow"], ["Новосибирск", "Asia/Novosibirsk"], ["Омск", "Asia/Omsk"], ["Екатеринбург", "Asia/Yekaterinburg"],
                ["Стамбул", "Europe/Istanbul"], ["Дубай", "Asia/Dubai"], ["Эр-Рияд", "Asia/Riyadh"], ["Пекин", "Asia/Shanghai"], ["Урумчи", "Asia/Urumqi"], ["Сеул", "Asia/Seoul"], ["Токио", "Asia/Tokyo"],
                ["Дели", "Asia/Kolkata"], ["Бангкок", "Asia/Bangkok"], ["Сингапур", "Asia/Singapore"], ["Сидней", "Australia/Sydney"],
                ["Лондон", "Europe/London"], ["Берлин", "Europe/Berlin"], ["Париж", "Europe/Paris"], ["Рим", "Europe/Rome"], ["Мадрид", "Europe/Madrid"], ["Киев", "Europe/Kyiv"], ["Минск", "Europe/Minsk"],
                ["Нью-Йорк", "America/New_York"], ["Чикаго", "America/Chicago"], ["Лос-Анджелес", "America/Los_Angeles"], ["Торонто", "America/Toronto"], ["Мехико", "America/Mexico_City"], ["Сан-Паулу", "America/Sao_Paulo"]
            ]
            property var cities: [["Алматы", "Asia/Almaty"], ["Астана", "Asia/Almaty"], ["Москва", "Europe/Moscow"], ["Дубай", "Asia/Dubai"], ["Лондон", "Europe/London"], ["Нью-Йорк", "America/New_York"]]
            property var offsets: ({})       // зона → смещение в минутах
            property int localOff: 0
            function refreshOffsets() {
                const zones = [...new Set(cities.map(c => c[1]).concat(catalog.map(c => c[1])))]
                App.qa('date +%z; for z; do TZ="$z" date +"$z %z"; done', zones, out => {
                    const p = s => (s[0] === "-" ? -1 : 1) * (parseInt(s.substring(1, 3)) * 60 + parseInt(s.substring(3, 5)))
                    root.localOff = p(out[0] || "+0000")
                    const o = {}; for (const l of out.slice(1)) { const a = l.split(" "); o[a[0]] = p(a[1]) }
                    root.offsets = o
                })
            }
            Timer { interval: 600000; running: true; repeat: true; onTriggered: root.refreshOffsets() }
            function cityTime(z) { const off = offsets[z] !== undefined ? offsets[z] : localOff; return new Date(now.getTime() + (off - localOff) * 60000) }
            Component.onCompleted: {
                App.load("clock.json", {}, c => { if (c.cities) root.cities = c.cities; root.refreshOffsets() })
                App.load("alarms.json", [], a => root.alarms = a)
            }
            function saveCities() { App.save("clock.json", { cities: cities }) }

            // ---------- будильники ----------
            property var alarms: []           // {id, h, m, label, days: [1..7], on}
            function saveAlarms() { App.save("alarms.json", alarms) }
            readonly property var dayNames: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
            function daysText(d) {
                if (!d || d.length === 0) return "Один раз"
                if (d.length === 7) return "Каждый день"
                if (d.length === 5 && d.indexOf(6) === -1 && d.indexOf(7) === -1) return "По будням"
                if (d.length === 2 && d.indexOf(6) !== -1 && d.indexOf(7) !== -1) return "По выходным"
                return d.slice().sort().map(x => dayNames[x - 1]).join(", ")
            }
            function untilText(a) {
                const n = new Date(now); let best = null
                for (let k = 0; k < 8; k++) {
                    const t = new Date(n.getFullYear(), n.getMonth(), n.getDate() + k, a.h, a.m, 0)
                    const wd = t.getDay() === 0 ? 7 : t.getDay()
                    if (t > n && (!a.days || a.days.length === 0 || a.days.indexOf(wd) !== -1)) { best = t; break }
                }
                if (!best) return ""
                const mins = Math.round((best - n) / 60000)
                return "через " + (mins >= 60 ? Math.floor(mins / 60) + " ч " : "") + (mins % 60) + " мин"
            }

            // ---------- шапка ----------
            Rectangle {
                id: header; width: parent.width; height: 54; color: Theme.toolbar
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                Seg { anchors.centerIn: parent; model: ["Мировые часы", "Будильник", "Секундомер", "Таймер"]; itemWidth: 124; current: root.tab; onPicked: i => root.tab = i }
                IconBtn { visible: root.tab < 2; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; icon: "plus"; size: 20
                    onClicked: root.tab === 0 ? picker.open() : alarmEd.open(null) }
            }
            component Page: Item { anchors.top: header.bottom; anchors.bottom: parent.bottom; width: parent.width
                property int idx: 0
                visible: opacity > 0; opacity: root.tab === idx ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } } }

            // ---------- мировые часы ----------
            Page {
                idx: 0
                GridView {
                    ScrollBar.vertical: ThinBar {}
                    id: wg
                    anchors.fill: parent; anchors.margins: 18
                    readonly property int cols: Math.max(2, Math.floor(width / 200))
                    cellWidth: width / cols; cellHeight: 230; clip: true
                    model: root.cities
                    delegate: Item {
                        id: cc
                        required property var modelData
                        required property int index
                        width: wg.cellWidth; height: wg.cellHeight
                        readonly property date t: root.cityTime(modelData[1])
                        readonly property int diff: ((root.offsets[modelData[1]] !== undefined ? root.offsets[modelData[1]] : root.localOff) - root.localOff) / 60
                        readonly property int dayDiff: Math.round((new Date(t.getFullYear(), t.getMonth(), t.getDate()) - new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate())) / 86400000)
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                            Face { anchors.horizontalCenter: parent.horizontalCenter; width: 128; height: 128; h: cc.t.getHours(); m: cc.t.getMinutes(); s: cc.t.getSeconds(); night: cc.t.getHours() < 6 || cc.t.getHours() >= 20
                                scale: cm.containsMouse ? 1.04 : 1; Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } } }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: cc.modelData[0]; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: (cc.dayDiff === 0 ? "Сегодня" : cc.dayDiff > 0 ? "Завтра" : "Вчера") + ", " + (cc.diff === 0 ? "как у вас" : (cc.diff > 0 ? "+" : "−") + Math.abs(cc.diff) + " ч"); color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: App.pad(cc.t.getHours()) + ":" + App.pad(cc.t.getMinutes()); color: Theme.fg; font.family: Theme.font; font.pixelSize: 24; font.weight: Font.Light; font.features: { "tnum": 1 } }
                        }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.RightButton
                            onClicked: m => { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [{ text: "Удалить «" + cc.modelData[0] + "»", icon: "trash_can_outline", danger: true, action: () => { const l = root.cities.slice(); l.splice(cc.index, 1); root.cities = l; root.saveCities() } }]) } }
                    }
                }
            }

            // ---------- будильник ----------
            Page {
                idx: 1
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: al
                    anchors.fill: parent; anchors.margins: 18; spacing: 10; clip: true
                    model: root.alarms
                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal } NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.spring; easing.type: Easing.OutBack } }
                    delegate: Rectangle {
                        id: ar
                        required property var modelData
                        required property int index
                        width: al.width; height: 92; radius: 14; color: Theme.card; border.color: Theme.stroke
                        Column {
                            x: 22; anchors.verticalCenter: parent.verticalCenter
                            Text { text: App.pad(ar.modelData.h) + ":" + App.pad(ar.modelData.m); color: ar.modelData.on ? Theme.fg : Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 44; font.weight: Font.Light; font.features: { "tnum": 1 } }
                            Text { text: (ar.modelData.label || "Будильник") + " · " + root.daysText(ar.modelData.days) + (ar.modelData.on ? " · " + root.untilText(ar.modelData) : ""); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        Toggle { anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; on: ar.modelData.on
                            onToggled: { root.alarms = root.alarms.map(a => a.id === ar.modelData.id ? Object.assign({}, a, { on: !a.on }) : a); root.saveAlarms() } }
                        MouseArea { anchors.fill: parent; anchors.rightMargin: 90; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [{ text: "Изменить", icon: "pencil_outline", action: () => alarmEd.open(ar.modelData) }, { text: "Удалить", icon: "trash_can_outline", danger: true, action: () => { root.alarms = root.alarms.filter(a => a.id !== ar.modelData.id); root.saveAlarms() } }]) } else alarmEd.open(ar.modelData) } }
                    }
                }
                Column {
                    anchors.centerIn: parent; spacing: 10; visible: root.alarms.length === 0
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "alarm"; size: 60; color: Theme.faint }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Будильников нет"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Будильник сработает, даже если приложение «Часы» закрыто"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                    Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Добавить будильник"; primary: true; onClicked: alarmEd.open(null) }
                }
            }

            // ---------- секундомер ----------
            Page {
                idx: 2
                QtObject {
                    id: sw
                    property bool running: false
                    property real base: 0        // накоплено до последнего старта (мс)
                    property real started: 0
                    property var laps: []        // длительности кругов (мс)
                    property real lapStart: 0
                    function elapsed() { return base + (running ? root.now.getTime() - started : 0) }
                    function toggle() { if (running) { base += Date.now() - started; running = false } else { started = Date.now(); running = true } root.now = new Date() }
                    function lap() { if (running) { const e = elapsed(); laps = [e - lapStart].concat(laps); lapStart = e } else { base = 0; laps = []; lapStart = 0; root.now = new Date() } }
                }
                function fmt(ms) { const cs = Math.floor(ms / 10) % 100, s = Math.floor(ms / 1000); return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + App.pad(Math.floor(s / 60) % 60) + ":" + App.pad(s % 60) + "," + App.pad(cs) }
                Text {
                    id: swt; anchors.horizontalCenter: parent.horizontalCenter; y: 40
                    text: parent.fmt(sw.elapsed())
                    color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 86; font.weight: Font.Thin; font.features: { "tnum": 1 }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 170; spacing: 220
                    component Round: Rectangle {
                        property string label; property color tint; property color ink: "white"
                        signal hit()
                        width: 84; height: 84; radius: 42; color: Qt.rgba(tint.r, tint.g, tint.b, 0.25)
                        Rectangle { anchors.centerIn: parent; width: 76; height: 76; radius: 38; color: "transparent"; border.color: parent.color; border.width: 2 }
                        Text { anchors.centerIn: parent; text: parent.label; color: parent.ink; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Medium }
                        scale: rm.pressed ? 0.92 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } }
                        Behavior on color { ColorAnimation { duration: Theme.normal } }
                        MouseArea { id: rm; anchors.fill: parent; onClicked: parent.hit() }
                    }
                    Round { label: sw.running || sw.elapsed() === 0 ? "Круг" : "Сброс"; tint: "#8e8e93"; ink: Theme.fg; opacity: sw.elapsed() === 0 ? 0.5 : 1; onHit: sw.lap() }
                    Round { label: sw.running ? "Стоп" : "Старт"; tint: sw.running ? Theme.red : Theme.green; ink: sw.running ? Theme.red : Theme.green; onHit: sw.toggle() }
                }
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    anchors.top: parent.top; anchors.topMargin: 280; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 60, 520); clip: true
                    model: sw.running || sw.laps.length ? [sw.elapsed() - sw.lapStart].concat(sw.laps) : []
                    readonly property real best: sw.laps.length > 1 ? Math.min(...sw.laps) : -1
                    readonly property real worst: sw.laps.length > 1 ? Math.max(...sw.laps) : -1
                    delegate: Item {
                        required property real modelData
                        required property int index
                        width: ListView.view.width; height: 40
                        readonly property color c: index > 0 && modelData === ListView.view.best ? Theme.green : index > 0 && modelData === ListView.view.worst ? Theme.red : Theme.fg
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Круг " + (sw.laps.length - index + 1); color: parent.c; font.family: Theme.font; font.pixelSize: 15 }
                        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: parent.parent.parent.parent.fmt(modelData); color: parent.c; font.family: Theme.font; font.pixelSize: 15; font.features: { "tnum": 1 } }
                    }
                }
            }

            // ---------- таймер ----------
            Page {
                idx: 3
                id: tp
                property real total: 0
                property real endAt: 0
                property real leftMs: 0
                property bool running: false
                property bool paused: false
                readonly property real remain: running ? (paused ? leftMs : Math.max(0, endAt - root.now.getTime())) : 0
                onRemainChanged: if (running && !paused && remain <= 0) finish()
                Timer { interval: 200; running: tp.running && !tp.paused; repeat: true; onTriggered: root.now = new Date() }
                function start(sec) { if (sec <= 0) return; total = sec * 1000; endAt = Date.now() + total; running = true; paused = false; root.now = new Date() }
                function pause() { if (paused) { endAt = Date.now() + leftMs; paused = false } else { leftMs = endAt - Date.now(); paused = true } }
                function cancel() { running = false; paused = false }
                function finish() { running = false; ring.play(); App.notify("Таймер", "Время вышло"); done.shown = true }
                function fmt(ms) { const s = Math.ceil(ms / 1000); return (s >= 3600 ? Math.floor(s / 3600) + ":" + App.pad(Math.floor(s / 60) % 60) : App.pad(Math.floor(s / 60))) + ":" + App.pad(s % 60) }
                // выбор времени
                Column {
                    anchors.centerIn: parent; spacing: 22; visible: !tp.running
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                        Spin { id: th; max: 23 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "ч"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 16 }
                        Spin { id: tmm; value: 5 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "мин"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 16 }
                        Spin { id: ts; step: 5 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "сек"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 16 }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                        Repeater { model: [[1, "1 мин"], [3, "3 мин"], [5, "5 мин"], [10, "10 мин"], [15, "15 мин"], [25, "25 мин"], [60, "1 ч"]]
                            Rectangle { required property var modelData; width: 66; height: 30; radius: 15; color: pm.containsMouse ? Theme.cardHi : Theme.card; border.color: Theme.stroke
                                Text { anchors.centerIn: parent; text: modelData[1]; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: tp.start(modelData[0] * 60) } } }
                    }
                    Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "  Старт  "; primary: true; height: 36; onClicked: tp.start(th.value * 3600 + tmm.value * 60 + ts.value) }
                }
                // идёт отсчёт
                Item {
                    anchors.centerIn: parent; width: 320; height: 320; visible: tp.running
                    Canvas {
                        id: ringC; anchors.fill: parent
                        property real frac: tp.total > 0 ? tp.remain / tp.total : 0
                        onFracChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset(); const r = width / 2 - 10
                            c.lineWidth = 9; c.lineCap = "round"
                            c.strokeStyle = Theme.track; c.beginPath(); c.arc(width / 2, height / 2, r, 0, 2 * Math.PI); c.stroke()
                            c.strokeStyle = Theme.orange; c.beginPath(); c.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * frac); c.stroke()
                        }
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 4
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: tp.fmt(tp.remain); color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 60; font.weight: Font.Light; font.features: { "tnum": 1 } }
                        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                            Glyph { name: "bell_outline"; size: 14; color: Theme.dim }
                            Text { text: { const e = new Date(tp.paused ? Date.now() + tp.leftMs : tp.endAt); return App.pad(e.getHours()) + ":" + App.pad(e.getMinutes()) } color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 } }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 26; spacing: 12; visible: tp.running
                    Btn { text: "Отмена"; onClicked: tp.cancel() }
                    Btn { text: tp.paused ? "Продолжить" : "Пауза"; primary: true; onClicked: tp.pause() }
                }
            }
            MediaPlayer {
                id: ring
                source: Theme.assets + "sounds/alarm.wav"
                loops: 3
                audioOutput: AudioOutput { volume: 0.9 }
            }
            // окно «Время вышло»
            Item {
                id: done
                anchors.fill: parent; z: 900
                property bool shown: false
                visible: shown || dc.opacity > 0
                Rectangle { anchors.fill: parent; color: "#66000000"; opacity: done.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
                Rectangle {
                    id: dc; anchors.centerIn: parent; width: 300; height: 200; radius: 18; color: Theme.light ? "#fbfbfd" : "#121a33"
                    opacity: done.shown ? 1 : 0; scale: done.shown ? 1 : 0.8
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    Column { anchors.centerIn: parent; spacing: 12
                        Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "timer_sand"; size: 48; color: Theme.orange
                            SequentialAnimation on rotation { running: done.shown; loops: Animation.Infinite; NumberAnimation { to: 15; duration: 120 } NumberAnimation { to: -15; duration: 240 } NumberAnimation { to: 0; duration: 120 } PauseAnimation { duration: 600 } } }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Время вышло"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 18; font.weight: Font.DemiBold }
                        Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "  Стоп  "; primary: true; onClicked: { ring.stop(); done.shown = false } } }
                }
            }

            // ---------- выбор города ----------
            Item {
                id: picker
                anchors.fill: parent; z: 880
                property bool shown: false
                visible: shown || pc.opacity > 0
                function open() { shown = true; pq.text = ""; pq.input.forceActiveFocus() }
                Rectangle { anchors.fill: parent; color: "#55000000"; opacity: picker.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    MouseArea { anchors.fill: parent; enabled: picker.shown; onClicked: picker.shown = false } }
                Rectangle {
                    id: pc; anchors.centerIn: parent; width: 360; height: 440; radius: 14; color: Theme.light ? "#fbfbfd" : "#121a33"; border.color: Theme.stroke
                    opacity: picker.shown ? 1 : 0; scale: picker.shown ? 1 : 0.9
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    MouseArea { anchors.fill: parent }
                    Text { x: 16; y: 14; text: "Добавить город"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                    SrchField { id: pq; x: 14; y: 44; width: parent.width - 28; placeholder: "Город" }
                    ListView {
                        ScrollBar.vertical: ThinBar {}
                        anchors.fill: parent; anchors.topMargin: 82; anchors.bottomMargin: 10; anchors.leftMargin: 8; anchors.rightMargin: 8; clip: true
                        model: root.catalog.filter(c => c[0].toLowerCase().indexOf(pq.text.toLowerCase()) !== -1)
                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width; height: 36; radius: 7; color: lm.containsMouse ? Theme.accent : "transparent"
                            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: lm.containsMouse ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 13 }
                            Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: { const o = root.offsets[modelData[1]]; return o === undefined ? "" : "UTC" + (o >= 0 ? "+" : "−") + Math.abs(o / 60) } color: lm.containsMouse ? "#ddffffff" : Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                            MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.cities = root.cities.concat([modelData]); root.saveCities(); picker.shown = false } }
                        }
                    }
                }
            }

            // ---------- редактор будильника ----------
            Item {
                id: alarmEd
                anchors.fill: parent; z: 880
                property bool shown: false
                property var editing: null
                property var days: []
                visible: shown || ae.opacity > 0
                function open(a) { editing = a; const d = new Date(); ah.value = a ? a.h : d.getHours(); am.value = a ? a.m : (d.getMinutes() + 1) % 60; lbl.text = a ? a.label : ""; days = a ? (a.days || []).slice() : []; shown = true }
                function save() {
                    const rec = { id: editing ? editing.id : String(Date.now()), h: ah.value, m: am.value, label: lbl.text.trim(), days: days.slice().sort(), on: true }
                    root.alarms = (editing ? root.alarms.map(a => a.id === editing.id ? rec : a) : root.alarms.concat([rec])).sort((x, y) => x.h * 60 + x.m - y.h * 60 - y.m)
                    root.saveAlarms(); shown = false
                }
                Rectangle { anchors.fill: parent; color: "#55000000"; opacity: alarmEd.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    MouseArea { anchors.fill: parent; enabled: alarmEd.shown; onClicked: alarmEd.shown = false } }
                Rectangle {
                    id: ae; anchors.centerIn: parent; width: 380; height: 420; radius: 16; color: Theme.light ? "#fbfbfd" : "#121a33"; border.color: Theme.stroke
                    opacity: alarmEd.shown ? 1 : 0; scale: alarmEd.shown ? 1 : 0.9
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    MouseArea { anchors.fill: parent }
                    Text { x: 18; y: 16; text: alarmEd.editing ? "Изменить будильник" : "Новый будильник"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Row { anchors.horizontalCenter: parent.horizontalCenter; y: 48; spacing: 4
                        Spin { id: ah; max: 23 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 50; font.weight: Font.Light }
                        Spin { id: am } }
                    Row { anchors.horizontalCenter: parent.horizontalCenter; y: 214; spacing: 8
                        Repeater { model: 7
                            Rectangle { required property int index
                                readonly property bool on: alarmEd.days.indexOf(index + 1) !== -1
                                width: 38; height: 38; radius: 19; color: on ? Theme.orange : Theme.card; border.color: Theme.stroke
                                Behavior on color { ColorAnimation { duration: Theme.fast } }
                                Text { anchors.centerIn: parent; text: root.dayNames[index]; color: parent.on ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: { const d = alarmEd.days.slice(); const i = d.indexOf(index + 1); if (i === -1) d.push(index + 1); else d.splice(i, 1); alarmEd.days = d } } } } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 260; text: root.daysText(alarmEd.days); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    Field { id: lbl; x: 18; y: 290; width: parent.width - 36; placeholder: "Название (например, «Пары»)" }
                    Row { anchors.right: parent.right; anchors.rightMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; spacing: 8
                        Btn { visible: !!alarmEd.editing; text: "Удалить"; danger: true; onClicked: { root.alarms = root.alarms.filter(a => a.id !== alarmEd.editing.id); root.saveAlarms(); alarmEd.shown = false } }
                        Btn { text: "Отмена"; onClicked: alarmEd.shown = false }
                        Btn { text: "Сохранить"; primary: true; onClicked: alarmEd.save() } }
                }
            }
            Keys.onSpacePressed: { if (root.tab === 2) sw.toggle() }
            PopMenu { id: menu }
        }
    }
}
