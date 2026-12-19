// =====================================================================
//  Ssabitov — «Мониторинг системы» (диспетчер задач в духе Linux)
//   • таблица процессов как в htop / GNOME System Monitor: PID, пользователь,
//     состояние, ЦП, память, потоки, приоритет, команда; дерево процессов;
//   • сигналы: завершить, убить, приостановить, продолжить; приоритет (nice);
//   • сводка вверху: ядра ЦП, память и swap, сеть, диск, нагрузка;
//   • лёгкий: один запрос в систему за такт, строки таблицы обновляются на месте,
//     скрытая вкладка ничего не рисует.
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Мониторинг системы"
        w0: 1100; h0: 700
        minimumSize: Qt.size(640, 420)
        bgColor: Theme.light ? "#e8efe9" : "#050b08"
        cornerRad: 6
        ctrlRight: true
        readonly property color hud: Theme.light ? "#0a8f4a" : "#39ff88"

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property int tab: 0
            property int interval: Theme.lite ? 3000 : 2000

            // ---------- данные ----------
            property int ncpu: 1
            property int hz: 100
            property string me: ""
            property real cpu: 0
            property var cores: []
            property var mem: [0, 0, 0, 0]          // всего, доступно, swap всего, swap свободно (КБ)
            property var cpuHist: []
            property var memHist: []
            property var rxHist: []
            property var txHist: []
            property var diskHist: []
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
            property var prevTicks: ({})
            property real prevT: 0
            property int procCount: 0
            property int runCount: 0
            property var all: []                    // все процессы последнего замера

            Component.onCompleted: {
                App.q("nproc; id -un; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ //'; lspci 2>/dev/null | grep -m1 -iE 'vga|3d' | sed 's/.*: //'; getconf CLK_TCK", out => {
                    root.ncpu = +out[0] || 1; root.me = out[1] || ""; root.cpuName = out[2] || ""; root.gpuName = out[3] || ""; root.hz = +out[4] || 100
                    tick()
                })
            }
            Timer { interval: root.interval; running: true; repeat: true; onTriggered: root.tick() }
            function push(arr, v) { const a = arr.concat([v]); return a.length > 60 ? a.slice(a.length - 60) : a }

            // один запрос за такт: ЦП, память, сеть, диск, температура, аптайм, нагрузка, диск /usr и (если нужно) процессы
            function tick() {
                const wantProcs = tab === 0
                const procs = wantProcs
                    ? "echo '#P'; ps -eo pid=,ppid=,user:24=,s=,nlwp=,ni=,rss=,comm:16=,args= --sort=-rss 2>/dev/null | head -n 700; " +
                      "echo '#T'; awk '{ n = split($0, a, \") \"); split(a[n], f, \" \"); print $1, f[12] + f[13] }' /proc/[0-9]*/stat 2>/dev/null; "
                    : ""
                App.q("grep '^cpu' /proc/stat; echo '#M'; grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo | awk '{print $2}'; " +
                      "for k in rx tx; do cat /sys/class/net/*/statistics/${k}_bytes 2>/dev/null | awk '{s+=$1} END{printf \"%.0f\\n\", s}'; done; " +
                      "awk '$3 ~ /^(sd[a-z]|nvme[0-9]+n[0-9]+|vd[a-z]|mmcblk[0-9]+)$/ {s+=$6+$10} END{print s+0}' /proc/diskstats; " +
                      "cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -rn | head -n1; echo; cut -d' ' -f1 /proc/uptime; cut -d' ' -f1-3 /proc/loadavg; df -B1 --output=size,used /usr 2>/dev/null | tail -n1; " + procs, out => {
                    let i = 0
                    const st = []
                    while (i < out.length && out[i].indexOf("cpu") === 0) { st.push(out[i].trim().split(/\s+/).slice(1).map(Number)); i++ }
                    i++                                                       // #M
                    const rest = []
                    let pLines = [], tLines = [], section = ""
                    for (; i < out.length; i++) {
                        if (out[i] === "#P") { section = "P"; continue }
                        if (out[i] === "#T") { section = "T"; continue }
                        if (section === "P") pLines.push(out[i]); else if (section === "T") tLines.push(out[i]); else rest.push(out[i])
                    }
                    const busy = a => a[0] + a[1] + a[2] + a[5] + a[6] + a[7], total = a => a.reduce((x, y) => x + y, 0)
                    if (root.prevStat && st.length > 0) {
                        const d = total(st[0]) - total(root.prevStat), b = busy(st[0]) - busy(root.prevStat)
                        root.cpu = d > 0 ? Math.max(0, Math.min(100, 100 * b / d)) : 0
                        root.cores = st.slice(1).map((c, k) => { const p = root.prevCores[k]; if (!p) return 0; const dd = total(c) - total(p); return dd > 0 ? 100 * (busy(c) - busy(p)) / dd : 0 })
                        root.cpuHist = push(root.cpuHist, root.cpu)
                    }
                    if (st.length > 0) { root.prevStat = st[0]; root.prevCores = st.slice(1) }
                    root.mem = [+rest[0], +rest[1], +rest[2], +rest[3]]
                    root.memHist = push(root.memHist, root.mem[0] ? 100 * (root.mem[0] - root.mem[1]) / root.mem[0] : 0)
                    const rx = +rest[4] || 0, tx = +rest[5] || 0, dk = (+rest[6] || 0) * 512, sec = root.interval / 1000
                    if (root.prevNet >= 0) { root.rxRate = Math.max(0, (rx - root.prevNet) / sec); root.txRate = Math.max(0, (tx - root.prevNetTx) / sec); root.diskRate = Math.max(0, (dk - root.prevDisk) / sec) }
                    root.prevNet = rx; root.prevNetTx = tx; root.prevDisk = dk
                    root.rxHist = push(root.rxHist, root.rxRate); root.txHist = push(root.txHist, root.txRate); root.diskHist = push(root.diskHist, root.diskRate)
                    root.temp = rest[7] ? Math.round(+rest[7] / 1000) + " °C" : ""
                    const up = +rest[9] || 0; root.uptime = Math.floor(up / 86400) > 0 ? Math.floor(up / 86400) + " д " + Math.floor(up % 86400 / 3600) + " ч" : Math.floor(up / 3600) + " ч " + Math.floor(up % 3600 / 60) + " мин"
                    root.load = rest[10] || ""
                    const dk2 = (rest[11] || "").trim().split(/\s+/).map(Number); root.diskInfo = [dk2[0] || 0, dk2[1] || 0]

                    if (wantProcs) {
                        // тики процессора по каждому процессу → точный процент за интервал
                        const ticks = {}
                        for (const l of tLines) { const sp = l.indexOf(" "); if (sp > 0) ticks[l.slice(0, sp)] = +l.slice(sp + 1) }
                        const now = Date.now() / 1000, dt = root.prevT ? now - root.prevT : 0
                        const list = []
                        let running = 0
                        for (const l of pLines) {
                            const m = l.trim().match(/^(\d+)\s+(\d+)\s+(\S+)\s+(\S)\s+(\d+)\s+(\S+)\s+(\d+)\s+(.*)$/)
                            if (!m) continue
                            const rest2 = m[8], pid = +m[1], t = ticks[m[1]]
                            const pt = root.prevTicks[m[1]]
                            const pc = dt > 0 && t !== undefined && pt !== undefined ? Math.max(0, 100 * (t - pt) / root.hz / dt / root.ncpu) : 0
                            if (m[4] === "R") running++
                            list.push({ pid: pid, ppid: +m[2], user: m[3], st: m[4], thr: +m[5], nice: m[6] === "-" ? 0 : +m[6], mem: +m[7] * 1024,
                                        name: rest2.slice(0, 16).trim(), cmd: rest2.slice(17).trim(), cpu: pc, depth: 0 })
                        }
                        root.prevTicks = ticks; root.prevT = now
                        root.all = list; root.procCount = list.length; root.runCount = running
                        procTab.refresh()
                    }
                })
            }
            // ---------- команды процессам ----------
            function signal(p, sig, msg) {
                App.query(["kill", "-" + sig, String(p.pid)], (o, c) => {
                    if (c !== 0) toast.show("Нет прав: «" + p.name + "»"); else { toast.show(msg); root.tick() }
                })
            }
            function renice(p, n) {
                App.query(["renice", "-n", String(n), "-p", String(p.pid)], (o, c) => {
                    if (c !== 0) toast.show("Приоритет можно только понижать"); else { toast.show("Приоритет изменён"); root.tick() }
                })
            }
            function askKill(p, force) {
                if (!p) return
                const sys = ["sway", "quickshell", "Xwayland", "systemd", "pipewire", "wireplumber", "greetd", "dbus-broker", "dbus-daemon"].indexOf(p.name) !== -1
                sheet.ask((force ? "Принудительно завершить «" : "Завершить «") + p.name + "»?",
                          sys ? "Это часть системы Ssabitov — после завершения может пропасть рабочий стол или звук." : (force ? "Несохранённые данные будут потеряны." : "Программа получит сигнал закрыться и сможет сохранить данные."),
                          force ? "Убить" : "Завершить", true, false, "", () => root.signal(p, force ? "KILL" : "TERM", "«" + p.name + "» завершён"))
            }
            function procMenu(p) {
                const stopped = p.st === "T"
                return [
                    { text: "Подробнее", icon: "information_outline", action: () => info.show(p) },
                    { sep: true },
                    { text: "Завершить", icon: "close", key: "Delete", action: () => root.askKill(p, false) },
                    { text: "Убить (принудительно)", icon: "close_circle", danger: true, action: () => root.askKill(p, true) },
                    { sep: true },
                    { text: stopped ? "Продолжить" : "Приостановить", icon: stopped ? "play" : "pause", action: () => root.signal(p, stopped ? "CONT" : "STOP", stopped ? "Продолжено" : "Приостановлено") },
                    { text: "Приоритет: обычный", action: () => root.renice(p, 0) },
                    { text: "Приоритет: низкий", action: () => root.renice(p, 10) },
                    { text: "Приоритет: самый низкий", action: () => root.renice(p, 19) }
                ]
            }
            function stateName(s) { return ({ R: "Работает", S: "Спит", D: "Ждёт диск", T: "Остановлен", Z: "Зомби", I: "Простой", t: "Отладка", X: "Завершён" })[s] || s }
            function stateColor(s) { return s === "R" ? Theme.green : (s === "D" ? Theme.orange : (s === "T" || s === "Z" ? Theme.red : Theme.faint)) }

            // ---------- верхняя панель ----------
            Rectangle {
                id: header; width: parent.width; height: 50; color: Theme.toolbar
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                Seg { x: 14; anchors.verticalCenter: parent.verticalCenter; model: ["Процессы", "Ресурсы"]; itemWidth: 110; current: root.tab; onPicked: i => { root.tab = i; root.tick() } }
                Row {
                    visible: root.tab === 0 && win.width > 760
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Seg { anchors.verticalCenter: parent.verticalCenter; model: ["Мои", "Активные", "Все"]; itemWidth: 76; current: procTab.filterMode; onPicked: i => { procTab.filterMode = i; procTab.refresh() } }
                    IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "format_list_bulleted"; active: procTab.tree; tip: "Дерево процессов"; onClicked: { procTab.tree = !procTab.tree; procTab.refresh() } }
                    SrchField { id: sf; anchors.verticalCenter: parent.verticalCenter; width: Math.max(150, Math.min(240, root.width * 0.2)); placeholder: "Поиск процесса"; onTextChanged: procTab.refresh() }
                }
            }

            // ---------- вкладка «Процессы» ----------
            Item {
                id: procTab
                visible: root.tab === 0
                anchors.top: header.bottom; anchors.bottom: parent.bottom; width: parent.width
                property string sortKey: "cpu"
                property bool asc: false
                property int selPid: -1
                property int filterMode: 0         // 0 мои, 1 активные, 2 все
                property bool tree: false
                property var sel: null
                function updateSel() {
                    let f = null
                    for (let i = 0; i < lm.count; i++) {
                        const r = lm.get(i)
                        if (r.pid === selPid) { f = { pid: r.pid, name: r.name, user: r.user, st: r.st, mem: r.mem, nice: r.nice, cpu: r.cpu, thr: r.thr, cmd: r.cmd }; break }
                    }
                    sel = f
                }
                onSelPidChanged: updateSel()
                readonly property real tw: width - 28
                // какие колонки помещаются
                readonly property real wPid: 70
                readonly property real wCpu: 96
                readonly property real wMem: 104
                readonly property real wState: tw > 660 ? 104 : 0
                readonly property real wUser: tw > 780 ? 112 : 0
                readonly property real wThr: tw > 960 ? 70 : 0
                readonly property real wNice: tw > 1040 ? 70 : 0
                readonly property real wCmd: tw > 1240 ? 320 : 0
                readonly property real wName: tw - wPid - wCpu - wMem - wState - wUser - wThr - wNice - wCmd

                ListModel { id: lm }
                function copyRow(i) { const r = lm.get(i); return { pid: r.pid, name: r.name, user: r.user, st: r.st, mem: r.mem, nice: r.nice, cpu: r.cpu, thr: r.thr, cmd: r.cmd } }

                // отобрать, отсортировать и обновить таблицу «на месте»
                function refresh() {
                    const q = sf.text.toLowerCase(), k = sortKey, a = asc ? 1 : -1
                    // потоки ядра (память 0) не показываем — они только мешают; при поиске находятся как обычно
                    let l = root.all.filter(p => (q !== "" || p.mem > 0) &&
                                                  (filterMode === 2 || (filterMode === 0 ? p.user === root.me : (p.cpu > 0.05 || p.st === "R"))) &&
                                                  (q === "" || p.name.toLowerCase().indexOf(q) !== -1 || p.cmd.toLowerCase().indexOf(q) !== -1 || String(p.pid) === q))
                    const cmp = (x, y) => k === "name" || k === "user" || k === "cmd" ? a * String(x[k]).localeCompare(String(y[k])) : a * ((x[k] - y[k]) || (y.mem - x.mem))
                    l.sort(cmp)
                    if (tree) {
                        const byPid = {}, kids = {}
                        for (const p of l) byPid[p.pid] = p
                        const roots = []
                        for (const p of l) { if (byPid[p.ppid] && p.ppid !== p.pid) (kids[p.ppid] = kids[p.ppid] || []).push(p); else roots.push(p) }
                        const out = []
                        const walk = (p, d) => { p.depth = d; out.push(p); for (const c of (kids[p.pid] || [])) walk(c, d + 1) }
                        for (const r of roots) walk(r, 0)
                        l = out
                    } else for (const p of l) p.depth = 0
                    sync(l)
                }
                function sync(list) {
                    const keep = {}
                    for (const p of list) keep[p.pid] = true
                    for (let i = lm.count - 1; i >= 0; i--) if (!keep[lm.get(i).pid]) lm.remove(i)
                    for (let i = 0; i < list.length; i++) {
                        const p = list[i]
                        if (i < lm.count && lm.get(i).pid === p.pid) lm.set(i, p)
                        else {
                            let j = -1
                            for (let k2 = i + 1; k2 < lm.count; k2++) if (lm.get(k2).pid === p.pid) { j = k2; break }
                            if (j >= 0) { lm.move(j, i, 1); lm.set(i, p) } else lm.insert(i, p)
                        }
                    }
                    updateSel()
                }

                // заголовок таблицы
                Rectangle {
                    id: hdr; x: 0; width: parent.width; height: 30; color: Theme.window
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.sep }
                    component H: Item {
                        property string label; property string key; property real cw; property bool alignRight: false
                        width: cw; height: 30; visible: cw > 0
                        Text { anchors.verticalCenter: parent.verticalCenter; x: parent.alignRight ? parent.width - width - 12 : 10
                            text: parent.label + (procTab.sortKey === parent.key ? (procTab.asc ? "  ▲" : "  ▼") : "")
                            color: procTab.sortKey === parent.key ? win.hud : Theme.dim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { if (procTab.sortKey === parent.key) procTab.asc = !procTab.asc; else { procTab.sortKey = parent.key; procTab.asc = ["name", "user", "cmd"].indexOf(parent.key) !== -1 } procTab.refresh() } }
                    }
                    Row {
                        x: 14
                        H { label: "Процесс"; key: "name"; cw: procTab.wName }
                        H { label: "ЦП"; key: "cpu"; cw: procTab.wCpu; alignRight: true }
                        H { label: "Память"; key: "mem"; cw: procTab.wMem; alignRight: true }
                        H { label: "Состояние"; key: "st"; cw: procTab.wState }
                        H { label: "PID"; key: "pid"; cw: procTab.wPid; alignRight: true }
                        H { label: "Пользователь"; key: "user"; cw: procTab.wUser }
                        H { label: "Потоки"; key: "thr"; cw: procTab.wThr; alignRight: true }
                        H { label: "Nice"; key: "nice"; cw: procTab.wNice; alignRight: true }
                        H { label: "Команда"; key: "cmd"; cw: procTab.wCmd }
                    }
                }

                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: plist
                    anchors.top: hdr.bottom; anchors.bottom: bottomBar.top; width: parent.width
                    clip: true; model: lm; cacheBuffer: 600
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        id: pr
                        required property int index
                        required property int pid
                        required property string name
                        required property string user
                        required property string st
                        required property string cmd
                        required property real cpu
                        required property real mem
                        required property int thr
                        required property int nice
                        required property int depth
                        readonly property bool sel: procTab.selPid === pid
                        width: plist.width; height: 28
                        color: sel ? win.hud : (hm.containsMouse ? Theme.hover : (index % 2 ? (Theme.light ? "#06000000" : "#06ffffff") : "transparent"))
                        readonly property color ink: sel ? "white" : Theme.fg
                        readonly property color ink2: sel ? "#e6ffffff" : Theme.dim
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => {
                                procTab.selPid = pr.pid
                                if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, root.procMenu(procTab.copyRow(pr.index))) }
                            }
                            onDoubleClicked: info.show(procTab.copyRow(pr.index)) }
                        Row {
                            x: 14; height: parent.height
                            Item {
                                width: procTab.wName; height: parent.height
                                Image { x: 4 + Math.min(pr.depth, 8) * 14; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; sourceSize: Qt.size(32, 32); asynchronous: true
                                    source: { const p = Quickshell.iconPath(pr.name.toLowerCase(), true); return p !== "" ? p : Theme.assets + "apps/application-x-executable.svg" } }
                                Text { x: 26 + Math.min(pr.depth, 8) * 14; width: parent.width - x - 6; anchors.verticalCenter: parent.verticalCenter; text: pr.name; elide: Text.ElideRight; color: pr.ink; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                            }
                            Item { width: procTab.wCpu; height: parent.height
                                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; height: 18; radius: 4
                                    width: (procTab.wCpu - 8) * Math.min(1, pr.cpu / 100)
                                    color: pr.sel ? "#33ffffff" : Qt.rgba(win.hud.r, win.hud.g, win.hud.b, 0.22) }
                                Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                                    text: pr.cpu.toFixed(1).replace(".", ",") + " %"
                                    color: pr.cpu > 50 && !pr.sel ? Theme.orange : pr.ink; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.features: { "tnum": 1 } } }
                            Text { width: procTab.wMem; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: App.humanSize(pr.mem); color: pr.ink; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.features: { "tnum": 1 } }
                            Item { width: procTab.wState; height: parent.height; visible: width > 0
                                Row { x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                    Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: pr.sel ? "white" : root.stateColor(pr.st) }
                                    Text { text: root.stateName(pr.st); color: pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } } }
                            Text { width: procTab.wPid; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.pid; color: pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.features: { "tnum": 1 } }
                            Text { width: procTab.wUser; visible: width > 0; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: pr.user; elide: Text.ElideRight; color: pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                            Text { width: procTab.wThr; visible: width > 0; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.thr; color: pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                            Text { width: procTab.wNice; visible: width > 0; horizontalAlignment: Text.AlignRight; rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.nice; color: pr.nice > 0 ? Theme.orange : pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                            Text { width: procTab.wCmd; visible: width > 0; leftPadding: 10; anchors.verticalCenter: parent.verticalCenter; text: pr.cmd; elide: Text.ElideRight; color: pr.ink2; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                        }
                    }
                    Rectangle { // тонкий индикатор прокрутки
                        x: parent.width - 6; width: 4; radius: 2; color: Theme.faint
                        y: plist.visibleArea.yPosition * plist.height; height: Math.max(24, plist.visibleArea.heightRatio * plist.height)
                        visible: plist.visibleArea.heightRatio < 0.999; opacity: plist.moving || plist.flicking ? 0.7 : 0.25
                        Behavior on opacity { NumberAnimation { duration: 250 } } }
                    Text { anchors.centerIn: parent; visible: lm.count === 0; text: sf.text !== "" ? "Ничего не найдено" : "Нет процессов"; color: Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                }

                // нижняя панель: сводка слева, действия справа
                Rectangle {
                    id: bottomBar; anchors.bottom: parent.bottom; width: parent.width; height: 92; color: Theme.toolbar
                    Rectangle { width: parent.width; height: 1; color: Theme.sep }
                    // сводка
                    Row {
                        x: 14; y: 10; height: 44; spacing: 12
                        component Tile: Rectangle {
                            property string t; property string v; property string sub: ""; property color tint: win.hud; property real frac: -1
                            width: Math.max(96, (bottomBar.width - 28 - 36) / 4); height: 44; radius: 9
                            color: Theme.light ? "#f6faf7" : "#0a140f"; border.color: Theme.light ? "#b9d3c2" : "#17402a"
                            Text { x: 10; y: 5; text: parent.t; color: Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.weight: Font.DemiBold }
                            Text { x: 10; y: 19; text: parent.v; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                            Text { visible: parent.width > 150; anchors.right: parent.right; anchors.rightMargin: 10; y: 21; text: parent.sub; color: Theme.dim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                            Rectangle { visible: parent.frac >= 0; x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: parent.width - 16; height: 3; radius: 2; color: Theme.track
                                Rectangle { width: parent.width * Math.min(1, parent.parent.frac); height: parent.height; radius: 2; color: parent.parent.tint
                                    Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } } }
                        }
                        Tile { t: "ПРОЦЕССОР"; v: root.cpu.toFixed(0) + " %"; sub: root.ncpu + " ядер"; frac: root.cpu / 100; tint: win.hud }
                        Tile { t: "ПАМЯТЬ"; v: App.humanSize((root.mem[0] - root.mem[1]) * 1024); sub: "из " + App.humanSize(root.mem[0] * 1024); frac: root.mem[0] ? (root.mem[0] - root.mem[1]) / root.mem[0] : 0; tint: Theme.green }
                        Tile { t: "ПОДКАЧКА"; v: root.mem[2] > 0 ? App.humanSize((root.mem[2] - root.mem[3]) * 1024) : "нет"; sub: root.mem[2] > 0 ? "из " + App.humanSize(root.mem[2] * 1024) : ""; frac: root.mem[2] ? (root.mem[2] - root.mem[3]) / root.mem[2] : -1; tint: Theme.orange }
                        Tile { t: "ЗАДАЧИ"; v: root.procCount + " процессов"; sub: root.runCount + " активных"; tint: Theme.purple }
                    }
                    // действия над выбранным процессом
                    Row {
                        x: 14; y: 58; height: 28; spacing: 8
                        Text { anchors.verticalCenter: parent.verticalCenter; width: Math.min(260, bottomBar.width * 0.28); elide: Text.ElideRight
                            text: procTab.sel ? procTab.sel.name + " · PID " + procTab.sel.pid : "Выберите процесс"; color: procTab.sel ? Theme.fg : Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Btn { text: "Завершить"; danger: true; disabled: !procTab.sel; onClicked: root.askKill(procTab.sel, false) }
                        Btn { text: "Убить"; disabled: !procTab.sel; onClicked: root.askKill(procTab.sel, true) }
                        Btn { text: procTab.sel && procTab.sel.st === "T" ? "Продолжить" : "Приостановить"; disabled: !procTab.sel
                              onClicked: { const p = procTab.sel; const stp = p.st === "T"; root.signal(p, stp ? "CONT" : "STOP", stp ? "Продолжено" : "Приостановлено") } }
                        Btn { text: "Подробнее"; disabled: !procTab.sel; onClicked: info.show(procTab.sel) }
                    }
                }
            }

            // ---------- вкладка «Ресурсы» ----------
            Flickable {
                ScrollBar.vertical: ThinBar {}
                id: perfTab
                visible: root.tab === 1
                anchors.top: header.bottom; anchors.bottom: parent.bottom; width: parent.width
                contentHeight: pcol.height + 32; clip: true; boundsBehavior: Flickable.StopAtBounds
                readonly property bool two: width > 820
                readonly property real cardW: two ? (width - 48) / 2 : width - 32
                component Card: Rectangle {
                    property string title; property string big; property string sub; property color tint: win.hud
                    default property alias body: bd.data
                    width: perfTab.cardW; height: 200; radius: 14; color: Theme.light ? "#f6faf7" : "#0a140f"; border.color: Theme.light ? "#b9d3c2" : "#17402a"
                    Text { x: 16; y: 14; text: parent.title; color: Theme.dim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { x: 16; y: 32; text: parent.big; color: parent.tint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 26; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 18; width: parent.width * 0.55; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: parent.sub; color: Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                    Item { id: bd; x: 12; y: 76; width: parent.width - 24; height: parent.height - 88 }
                }
                Flow {
                    id: pcol; x: 16; y: 16; spacing: 16; width: parent.width - 32
                    Card { title: "Процессор"; big: root.cpu.toFixed(0) + " %"; sub: root.cpuName; tint: win.hud
                        Graph { anchors.fill: parent; values: root.cpuHist; lineColor: win.hud; active: perfTab.visible } }
                    Card { title: "Память"; tint: Theme.green
                        big: App.humanSize((root.mem[0] - root.mem[1]) * 1024)
                        sub: "из " + App.humanSize(root.mem[0] * 1024) + (root.mem[2] > 0 ? " · zram " + App.humanSize((root.mem[2] - root.mem[3]) * 1024) : "")
                        Graph { anchors.fill: parent; values: root.memHist; lineColor: Theme.green; active: perfTab.visible } }
                    Card { title: "Сеть"; tint: Theme.purple; big: "↓ " + App.humanSize(root.rxRate) + "/с"; sub: "↑ " + App.humanSize(root.txRate) + "/с"
                        Graph { anchors.fill: parent; values: root.rxHist; values2: root.txHist; lineColor: Theme.purple; maxV: Math.max(65536, ...root.rxHist, ...root.txHist); active: perfTab.visible } }
                    Card { title: "Диск"; tint: Theme.orange; big: App.humanSize(root.diskRate) + "/с"
                        sub: root.diskInfo[0] ? "занято " + App.humanSize(root.diskInfo[1]) + " из " + App.humanSize(root.diskInfo[0]) : ""
                        Graph { anchors.fill: parent; values: root.diskHist; lineColor: Theme.orange; maxV: Math.max(1048576, ...root.diskHist); active: perfTab.visible } }
                    // ядра процессора
                    Rectangle {
                        width: parent.width; radius: 14; color: Theme.light ? "#f6faf7" : "#0a140f"; border.color: Theme.light ? "#b9d3c2" : "#17402a"
                        readonly property int cols: Math.max(2, Math.min(root.cores.length || 1, Math.floor((width - 32) / 92)))
                        height: 52 + Math.ceil(root.cores.length / cols) * 46
                        Text { x: 16; y: 14; text: "Ядра процессора · " + root.cores.length; color: Theme.dim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Grid {
                            x: 16; y: 42; columns: parent.cols; spacing: 10
                            Repeater {
                                model: root.cores
                                Item {
                                    required property real modelData
                                    required property int index
                                    width: (parent.parent.width - 32 - (parent.parent.cols - 1) * 10) / parent.parent.cols; height: 36
                                    Rectangle { anchors.fill: parent; radius: 8; color: Theme.track }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(3, parent.height * modelData / 100); radius: 8; color: win.hud; opacity: 0.85
                                        Behavior on height { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } }
                                    Text { anchors.centerIn: parent; text: Math.round(modelData) + "%"; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                            }
                        }
                    }
                    Rectangle {
                        readonly property bool wide: width > 760
                        width: parent.width; height: wide ? 96 : 150; radius: 14; color: Theme.light ? "#f6faf7" : "#0a140f"; border.color: Theme.light ? "#b9d3c2" : "#17402a"
                        Grid {
                            anchors.centerIn: parent; columns: parent.wide ? 4 : 2; columnSpacing: 44; rowSpacing: 16
                            component Stat: Column { property string t; property string v; spacing: 4
                                Text { text: parent.t; color: Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                Text { text: parent.v || "—"; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; font.weight: Font.DemiBold } }
                            Stat { t: "Работает"; v: root.uptime }
                            Stat { t: "Нагрузка (1/5/15 мин)"; v: root.load }
                            Stat { t: "Температура"; v: root.temp }
                            Stat { t: "Видеокарта"; v: root.gpuName.length > 34 ? root.gpuName.substring(0, 34) + "…" : root.gpuName }
                        }
                    }
                }
            }

            Keys.onDeletePressed: if (root.tab === 0 && procTab.sel) askKill(procTab.sel, false)

            // ---------- подробности о процессе ----------
            Item {
                id: info
                anchors.fill: parent; z: 850
                property var p: null
                property var rows: []
                property bool shown: false
                visible: shown || ic.opacity > 0
                function show(pp) {
                    p = { pid: pp.pid, name: pp.name, user: pp.user, mem: pp.mem, st: pp.st }
                    shown = true
                    rows = [["PID", pp.pid], ["Пользователь", pp.user], ["Состояние", root.stateName(pp.st)], ["Память", App.humanSize(pp.mem)], ["Приоритет (nice)", pp.nice]]
                    App.qa('cat /proc/$1/cmdline 2>/dev/null | tr "\\0" " "; echo; ps -o lstart=,nlwp=,ppid= -p $1', [String(pp.pid)], out => {
                        const s = (out[1] || "").trim().split(/\s+/)
                        info.rows = info.rows.concat([["Команда", out[0] || "—"], ["Потоков", s[5] || "—"], ["Родитель", s[6] || "—"], ["Запущен", s.slice(0, 5).join(" ")]])
                    })
                }
                Rectangle { anchors.fill: parent; color: "#55000000"; opacity: info.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    MouseArea { anchors.fill: parent; enabled: info.shown; onClicked: info.shown = false } }
                Rectangle {
                    id: ic; anchors.centerIn: parent; width: Math.min(480, parent.width - 40); height: icol.height + 36; radius: 14
                    color: Theme.light ? "#fbfbfd" : "#2a2b33"; border.color: Theme.stroke
                    opacity: info.shown ? 1 : 0; scale: info.shown ? 1 : 0.9
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    MouseArea { anchors.fill: parent }
                    Column {
                        id: icol; x: 18; y: 18; width: parent.width - 36; spacing: 7
                        Text { text: info.p ? info.p.name : ""; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Repeater { model: info.rows
                            Row { required property var modelData
                                Text { width: 130; text: modelData[0]; color: Theme.faint; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                                Text { width: icol.width - 130; text: modelData[1]; wrapMode: Text.WrapAnywhere; maximumLineCount: 4; elide: Text.ElideRight; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 } } }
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
                y: on ? parent.height - 110 : parent.height
                width: tt.width + 30; height: 34; radius: 17; z: 990; opacity: on ? 1 : 0
                color: Theme.light ? "#ee1d1d1f" : "#eef2f2f7"
                Behavior on y { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Text { id: tt; anchors.centerIn: parent; text: toast.text; color: Theme.light ? "white" : "#1d1d1f"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                function show(t) { text = t; on = true; th.restart() }
                Timer { id: th; interval: 2200; onTriggered: toast.on = false }
            }
        }
    }
}
