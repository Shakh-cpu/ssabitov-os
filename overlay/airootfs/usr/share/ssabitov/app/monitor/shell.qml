// =====================================================================
//  Ssabitov — «Мониторинг системы» (диспетчер задач)
// =====================================================================
import Quickshell
import QtQuick

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Мониторинг системы"
        w0: 980; h0: 660

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property int tab: 0
            property int interval: Theme.lite ? 3000 : 2000

            // ---------- сбор данных ----------
            property var procs: []
            property var prevCpu: ({})       // pid → секунды процессора
            property real prevT: 0
            property int ncpu: 1
            property string me: ""
            property var cpuHist: []
            property var memHist: []
            property var rxHist: []
            property var txHist: []
            property var diskHist: []
            property real cpu: 0
            property var cores: []
            property var mem: [0, 0, 0, 0]  // всего, доступно, swap всего, swap свободно (КБ)
            property real rxRate: 0
            property real txRate: 0
            property real diskRate: 0
            property var prevStat: null
            property var prevCores: []
            property real prevNet: -1
            property real prevNetTx: -1
            property real prevDisk: -1
            property string temp: ""
            property string uptime: ""
            property string load: ""
            property string cpuName: ""
            property string gpuName: ""
            property var diskInfo: [0, 0]
            Component.onCompleted: {
                App.q("nproc; id -un; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ //'; lspci 2>/dev/null | grep -m1 -iE 'vga|3d' | sed 's/.*: //'", out => {
                    root.ncpu = +out[0] || 1; root.me = out[1] || ""; root.cpuName = out[2] || ""; root.gpuName = out[3] || ""
                    tick()
                })
            }
            Timer { interval: root.interval; running: true; repeat: true; onTriggered: root.tick() }
            function push(arr, v) { const a = arr.concat([v]); return a.length > 60 ? a.slice(a.length - 60) : a }
            function tick() {
                App.q("grep '^cpu' /proc/stat; grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo | awk '{print $2}'; " +
                      "for k in rx tx; do cat /sys/class/net/*/statistics/${k}_bytes 2>/dev/null | awk '{s+=$1} END{printf \"%.0f\\n\", s}'; done; " +
                      "awk '$3 ~ /^(sd[a-z]|nvme[0-9]+n[0-9]+|vd[a-z]|mmcblk[0-9]+)$/ {s+=$6+$10} END{print s+0}' /proc/diskstats; " +
                      "cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -rn | head -n1; cut -d' ' -f1 /proc/uptime; cut -d' ' -f1-3 /proc/loadavg; df -B1 --output=size,used / | tail -n1", out => {
                    const st = out.filter(l => l.indexOf("cpu") === 0).map(l => l.trim().split(/\s+/).slice(1).map(Number))
                    const rest = out.filter(l => l.indexOf("cpu") !== 0)
                    const busy = a => a[0] + a[1] + a[2] + a[5] + a[6] + a[7], total = a => a.reduce((x, y) => x + y, 0)
                    if (root.prevStat) {
                        const d = total(st[0]) - total(root.prevStat), b = busy(st[0]) - busy(root.prevStat)
                        root.cpu = d > 0 ? Math.max(0, Math.min(100, 100 * b / d)) : 0
                        root.cores = st.slice(1).map((c, i) => { const p = root.prevCores[i]; if (!p) return 0; const dd = total(c) - total(p); return dd > 0 ? 100 * (busy(c) - busy(p)) / dd : 0 })
                        root.cpuHist = push(root.cpuHist, root.cpu)
                    }
                    root.prevStat = st[0]; root.prevCores = st.slice(1)
                    root.mem = [+rest[0], +rest[1], +rest[2], +rest[3]]
                    root.memHist = push(root.memHist, root.mem[0] ? 100 * (root.mem[0] - root.mem[1]) / root.mem[0] : 0)
                    const rx = +rest[4] || 0, tx = +rest[5] || 0, dk = (+rest[6] || 0) * 512, sec = root.interval / 1000
                    if (root.prevNet >= 0) { root.rxRate = Math.max(0, (rx - root.prevNet) / sec); root.txRate = Math.max(0, (tx - root.prevNetTx) / sec); root.diskRate = Math.max(0, (dk - root.prevDisk) / sec) }
                    root.prevNet = rx; root.prevNetTx = tx; root.prevDisk = dk
                    root.rxHist = push(root.rxHist, root.rxRate); root.txHist = push(root.txHist, root.txRate); root.diskHist = push(root.diskHist, root.diskRate)
                    root.temp = rest[7] ? Math.round(+rest[7] / 1000) + " °C" : ""
                    const up = +rest[8] || 0; root.uptime = Math.floor(up / 86400) > 0 ? Math.floor(up / 86400) + " д " + Math.floor(up % 86400 / 3600) + " ч" : Math.floor(up / 3600) + " ч " + Math.floor(up % 3600 / 60) + " мин"
                    root.load = rest[9] || ""
                    const dk2 = (rest[10] || "").trim().split(/\s+/).map(Number); root.diskInfo = [dk2[0] || 0, dk2[1] || 0]
                })
                if (tab === 0) App.q("ps -eo pid=,user:24=,cputimes=,rss=,comm= --sort=-rss | head -n 400", out => {
                    const now = Date.now() / 1000, dt = root.prevT ? now - root.prevT : 0
                    const prev = root.prevCpu, next = {}
                    const list = []
                    for (const l of out) {
                        const m = l.trim().match(/^(\d+)\s+(\S+)\s+(\d+)\s+(\d+)\s+(.+)$/)
                        if (!m) continue
                        const pid = +m[1], t = +m[3]
                        next[pid] = t
                        const pc = dt > 0 && prev[pid] !== undefined ? Math.max(0, 100 * (t - prev[pid]) / dt / root.ncpu) : 0
                        list.push({ pid: pid, user: m[2], cpu: pc, mem: +m[4] * 1024, name: m[5] })
                    }
                    root.prevCpu = next; root.prevT = now
                    root.procs = list
                })
            }

            // ---------- шапка ----------
            Rectangle {
                id: header; width: parent.width; height: 52; color: Theme.toolbar
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                Seg { anchors.centerIn: parent; model: ["Процессы", "Производительность"]; itemWidth: 150; current: root.tab; onPicked: i => { root.tab = i; if (i === 0) root.tick() } }
                SearchField { id: sf; visible: root.tab === 0; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 200; placeholder: "Поиск процесса" }
                Row {
                    visible: root.tab === 0; x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Toggle { id: allT; on: false; onToggled: on = !on; scale: 0.8; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Системные"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
            }

            // ---------- процессы ----------
            Item {
                id: procTab
                visible: opacity > 0; opacity: root.tab === 0 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                anchors.top: header.bottom; anchors.bottom: parent.bottom; width: parent.width
                property string sortKey: "cpu"
                property bool asc: false
                property int selPid: -1
                readonly property var shown: {
                    const q = sf.text.toLowerCase(), k = sortKey, a = asc ? 1 : -1
                    const l = root.procs.filter(p => (allT.on || (p.user === root.me && p.mem > 0)) && (q === "" || p.name.toLowerCase().indexOf(q) !== -1 || String(p.pid) === q))
                    l.sort((x, y) => k === "name" ? a * x.name.localeCompare(y.name) : a * ((x[k] - y[k]) || (y.mem - x.mem)))
                    return l
                }
                readonly property var sel: root.procs.find(p => p.pid === selPid) || null
                Rectangle {
                    id: hdr; width: parent.width; height: 30; color: Theme.window
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                    component H: Item {
                        property string label; property string key; property real w; property bool alignRight: false
                        width: w; height: 30
                        Text { anchors.verticalCenter: parent.verticalCenter; x: parent.alignRight ? parent.width - width - 12 : 10; text: parent.label + (procTab.sortKey === parent.key ? (procTab.asc ? "  ↑" : "  ↓") : "")
                            color: procTab.sortKey === parent.key ? Theme.fg : Theme.dim; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; onClicked: { if (procTab.sortKey === parent.key) procTab.asc = !procTab.asc; else { procTab.sortKey = parent.key; procTab.asc = parent.key === "name" } } }
                    }
                    Row { x: 12
                        H { label: "Процесс"; key: "name"; w: procTab.width - 24 - 110 - 120 - 90 - 140 }
                        H { label: "ЦП"; key: "cpu"; w: 110; alignRight: true }
                        H { label: "Память"; key: "mem"; w: 120; alignRight: true }
                        H { label: "PID"; key: "pid"; w: 90; alignRight: true }
                        H { label: "Пользователь"; key: "user"; w: 140 } }
                }
                ListView {
                    id: plist
                    anchors.top: hdr.bottom; anchors.bottom: bottomBar.top; width: parent.width
                    anchors.leftMargin: 8; anchors.rightMargin: 8; clip: true
                    model: procTab.shown
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        id: pr
                        required property var modelData
                        required property int index
                        readonly property bool sel: procTab.selPid === modelData.pid
                        x: 8; width: plist.width - 16; height: 30; radius: 6
                        color: sel ? Theme.accent : (index % 2 ? (Theme.light ? "#07000000" : "#07ffffff") : "transparent")
                        readonly property color ink: sel ? "white" : Theme.fg
                        readonly property color ink2: sel ? "#e6ffffff" : Theme.dim
                        Row {
                            x: 4; height: parent.height
                            Item {
                                width: procTab.width - 24 - 110 - 120 - 90 - 140; height: parent.height
                                Image { id: pi; x: 4; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; sourceSize: Qt.size(36, 36); asynchronous: true
                                    source: { const p = Quickshell.iconPath(pr.modelData.name.toLowerCase(), true); return p !== "" ? p : Theme.assets + "apps/application-x-executable.svg" } }
                                Text { x: 30; width: parent.width - 36; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData.name; elide: Text.ElideRight; color: pr.ink; font.family: Theme.font; font.pixelSize: 13 }
                            }
                            Item { width: 110; height: parent.height
                                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; height: 22; radius: 4; width: 100 * Math.min(1, pr.modelData.cpu / 100); color: pr.sel ? "#33ffffff" : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22); Behavior on width { NumberAnimation { duration: Theme.slow } } }
                                Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData.cpu.toFixed(1).replace(".", ",") + " %"; color: pr.modelData.cpu > 50 && !pr.sel ? Theme.orange : pr.ink; font.family: Theme.font; font.pixelSize: 12; font.features: { "tnum": 1 } } }
                            Text { width: 120; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: App.humanSize(pr.modelData.mem); color: pr.ink; font.family: Theme.font; font.pixelSize: 12; font.features: { "tnum": 1 } }
                            Text { width: 90; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData.pid; color: pr.ink2; font.family: Theme.font; font.pixelSize: 12 }
                            Text { width: 140; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData.user; elide: Text.ElideRight; color: pr.ink2; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { procTab.selPid = pr.modelData.pid; if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, root.procMenu(pr.modelData)) } }
                            onDoubleClicked: { procTab.selPid = pr.modelData.pid; info.show(pr.modelData) } }
                    }
                }
                Rectangle {
                    id: bottomBar; anchors.bottom: parent.bottom; width: parent.width; height: 48; color: Theme.toolbar
                    Rectangle { width: parent.width; height: 1; color: Theme.sep }
                    Row {
                        x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 22
                        component Mini: Column { property string t; property string v; property color c: Theme.fg
                            Text { text: parent.t; color: Theme.faint; font.family: Theme.font; font.pixelSize: 10 }
                            Text { text: parent.v; color: parent.c; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; font.features: { "tnum": 1 } } }
                        Mini { t: "ЦП"; v: root.cpu.toFixed(0) + " %"; c: Theme.accent }
                        Mini { t: "ПАМЯТЬ"; v: App.humanSize((root.mem[0] - root.mem[1]) * 1024) + " из " + App.humanSize(root.mem[0] * 1024); c: Theme.green }
                        Mini { t: "ПРОЦЕССОВ"; v: procTab.shown.length + " / " + root.procs.length }
                    }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "Завершить процесс"; danger: true; disabled: !procTab.sel; onClicked: root.askKill(procTab.sel, false) }
                }
            }

            // ---------- производительность ----------
            Flickable {
                id: perfTab
                visible: opacity > 0; opacity: root.tab === 1 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                anchors.top: header.bottom; anchors.bottom: parent.bottom; width: parent.width
                contentHeight: pcol.height + 32; clip: true; boundsBehavior: Flickable.StopAtBounds
                component Card: Rectangle {
                    property string title; property string big; property string sub; property color tint: Theme.accent
                    default property alias body: bd.data
                    width: (perfTab.width - 48) / 2; height: 210; radius: 14; color: Theme.card; border.color: Theme.stroke
                    Text { x: 16; y: 14; text: parent.title; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { x: 16; y: 32; text: parent.big; color: parent.tint; font.family: Theme.font; font.pixelSize: 26; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 18; width: parent.width * 0.55; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: parent.sub; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                    Item { id: bd; x: 12; y: 76; width: parent.width - 24; height: parent.height - 88 }
                }
                Column {
                    id: pcol; x: 16; y: 16; spacing: 16; width: parent.width - 32
                    Row {
                        spacing: 16
                        Card { title: "Процессор"; big: root.cpu.toFixed(0) + " %"; sub: root.cpuName; tint: Theme.accent
                            Graph { anchors.fill: parent; values: root.cpuHist; lineColor: Theme.accent } }
                        Card { title: "Память"; tint: Theme.green
                            big: App.humanSize((root.mem[0] - root.mem[1]) * 1024)
                            sub: "из " + App.humanSize(root.mem[0] * 1024) + (root.mem[2] > 0 ? " · zram " + App.humanSize((root.mem[2] - root.mem[3]) * 1024) : "")
                            Graph { anchors.fill: parent; values: root.memHist; lineColor: Theme.green } }
                    }
                    Row {
                        spacing: 16
                        Card { title: "Сеть"; tint: Theme.purple; big: "↓ " + App.humanSize(root.rxRate) + "/с"; sub: "↑ " + App.humanSize(root.txRate) + "/с"
                            Graph { anchors.fill: parent; values: root.rxHist; values2: root.txHist; lineColor: Theme.purple; maxV: Math.max(65536, ...root.rxHist, ...root.txHist) } }
                        Card { title: "Диск"; tint: Theme.orange; big: App.humanSize(root.diskRate) + "/с"
                            sub: root.diskInfo[0] ? "занято " + App.humanSize(root.diskInfo[1]) + " из " + App.humanSize(root.diskInfo[0]) : ""
                            Graph { anchors.fill: parent; values: root.diskHist; lineColor: Theme.orange; maxV: Math.max(1048576, ...root.diskHist) } }
                    }
                    // ядра процессора
                    Rectangle {
                        width: parent.width; height: 70 + Math.ceil(root.cores.length / 8) * 46; radius: 14; color: Theme.card; border.color: Theme.stroke
                        Text { x: 16; y: 14; text: "Ядра процессора · " + root.cores.length; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Grid {
                            x: 16; y: 42; columns: 8; spacing: 10
                            Repeater {
                                model: root.cores
                                Item {
                                    required property real modelData
                                    required property int index
                                    width: (perfTab.width - 32 - 32 - 70) / 8; height: 36
                                    Rectangle { anchors.fill: parent; radius: 8; color: Theme.track }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(3, parent.height * modelData / 100); radius: 8; color: Theme.accent; opacity: 0.85
                                        Behavior on height { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } }
                                    Text { anchors.centerIn: parent; text: Math.round(modelData) + "%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 96; radius: 14; color: Theme.card; border.color: Theme.stroke
                        Row {
                            anchors.centerIn: parent; spacing: 40
                            component Stat: Column { property string t; property string v; spacing: 4
                                Text { text: parent.t; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                                Text { text: parent.v || "—"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold } }
                            Stat { t: "Работает"; v: root.uptime }
                            Stat { t: "Нагрузка (1/5/15 мин)"; v: root.load }
                            Stat { t: "Температура"; v: root.temp }
                            Stat { t: "Видеокарта"; v: root.gpuName.length > 34 ? root.gpuName.substring(0, 34) + "…" : root.gpuName }
                        }
                    }
                }
            }

            function procMenu(p) {
                return [
                    { text: "Подробнее", icon: "information_outline", action: () => info.show(p) },
                    { sep: true },
                    { text: "Завершить", icon: "close", key: "Delete", action: () => root.askKill(p, false) },
                    { text: "Снять принудительно", icon: "close_circle", danger: true, action: () => root.askKill(p, true) }
                ]
            }
            function askKill(p, force) {
                if (!p) return
                const sys = ["sway", "quickshell", "Xwayland", "systemd", "pipewire", "wireplumber", "greetd", "dbus-broker", "dbus-daemon"].indexOf(p.name) !== -1
                sheet.ask((force ? "Снять принудительно «" : "Завершить «") + p.name + "»?",
                          sys ? "Это часть системы Ssabitov — после завершения может пропасть рабочий стол или звук." : (force ? "Несохранённые данные будут потеряны." : "Программа получит сигнал закрыться и сможет сохранить данные."),
                          force ? "Снять" : "Завершить", true, false, "", () => {
                    App.query(["kill", force ? "-KILL" : "-TERM", String(p.pid)], (o, c) => { if (c !== 0) toast.show("Нет прав на завершение «" + p.name + "»"); else { toast.show("«" + p.name + "» завершён"); root.tick() } })
                })
            }
            Keys.onDeletePressed: if (root.tab === 0 && procTab.sel) askKill(procTab.sel, false)

            // подробности о процессе
            Sheet { id: info2 }
            Item {
                id: info
                anchors.fill: parent; z: 850
                property var p: null
                property var rows: []
                property bool shown: false
                visible: shown || ic.opacity > 0
                function show(pp) {
                    p = pp; shown = true; rows = [["PID", pp.pid], ["Пользователь", pp.user], ["Память", App.humanSize(pp.mem)]]
                    App.qa('cat /proc/$1/cmdline 2>/dev/null | tr "\\0" " "; echo; ps -o lstart=,nlwp=,ppid= -p $1', [String(pp.pid)], out => {
                        const s = (out[1] || "").trim().split(/\s+/)
                        info.rows = info.rows.concat([["Команда", out[0] || "—"], ["Потоков", s[5] || "—"], ["Родитель", s[6] || "—"], ["Запущен", s.slice(0, 5).join(" ")]])
                    })
                }
                Rectangle { anchors.fill: parent; color: "#55000000"; opacity: info.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    MouseArea { anchors.fill: parent; enabled: info.shown; onClicked: info.shown = false } }
                Rectangle {
                    id: ic; anchors.centerIn: parent; width: 440; height: icol.height + 36; radius: 14
                    color: Theme.light ? "#fbfbfd" : "#2a2b33"; border.color: Theme.stroke
                    opacity: info.shown ? 1 : 0; scale: info.shown ? 1 : 0.9
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    MouseArea { anchors.fill: parent }
                    Column {
                        id: icol; x: 18; y: 18; width: parent.width - 36; spacing: 7
                        Text { text: info.p ? info.p.name : ""; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Repeater { model: info.rows
                            Row { required property var modelData
                                Text { width: 110; text: modelData[0]; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                                Text { width: icol.width - 110; text: modelData[1]; wrapMode: Text.WrapAnywhere; maximumLineCount: 4; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 } } }
                        Row { anchors.right: parent.right; spacing: 8
                            Btn { text: "Завершить"; danger: true; onClicked: { info.shown = false; root.askKill(info.p, false) } }
                            Btn { text: "Готово"; primary: true; onClicked: info.shown = false } }
                    }
                }
            }
            Sheet { id: sheet }
            PopMenu { id: menu }
            Rectangle {
                id: toast
                property string text: ""
                property bool on: false
                anchors.horizontalCenter: parent.horizontalCenter
                y: on ? parent.height - 100 : parent.height
                width: tt.width + 30; height: 34; radius: 17; z: 990; opacity: on ? 1 : 0
                color: Theme.light ? "#ee1d1d1f" : "#eef2f2f7"
                Behavior on y { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Text { id: tt; anchors.centerIn: parent; text: toast.text; color: Theme.light ? "white" : "#1d1d1f"; font.family: Theme.font; font.pixelSize: 12 }
                function show(t) { text = t; on = true; th.restart() }
                Timer { id: th; interval: 2200; onTriggered: toast.on = false }
            }
        }
    }
}
