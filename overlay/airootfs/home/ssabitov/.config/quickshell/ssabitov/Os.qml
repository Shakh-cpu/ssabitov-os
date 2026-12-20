// =====================================================================
//  Ssabitov Shell — общее состояние системы и все действия
// =====================================================================
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: st

    readonly property string home: Quickshell.env("HOME")
    readonly property string deskDir: home + "/Desktop"

    // ---------- какое окно открыто (одно за раз) ----------
    // "" | launcher | cc | volume | notif | menu | power | wall | about | switcher | overview | ctx | confirm
    property string panel: ""
    property string ccPage: "main"
    function toggle(p) {
        const was = panel === p
        panel = was ? "" : p
        if (!was) onOpen(p)
    }
    function show(p) { panel = p; onOpen(p) }
    function close() { panel = "" }
    function onOpen(p) {
        if (p === "cc") { ccPage = "main"; refreshVolume(); refreshBrightness(); refreshBt(false) }
        if (p === "launchpad" || p === "spotlight") refreshApps()
        if (p === "volume") { refreshVolume(); refreshSinks() }
        if (p === "wall") refreshWallpapers()
        if (p === "about") aboutProc.running = true
        if (p === "launcher") checkInstalled()
    }

    // ---------- система ----------
    property bool isLive: false
    property string userName: "Ssabitov"
    property int cpu: 0
    property int ram: 0
    property int ssd: 0
    property int rx: 0
    property int tx: 0
    property var cpuHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property int battery: -1            // -1 = батареи нет
    property bool charging: false
    property string layout: "EN"
    property var about: []
    property bool locked: false

    function speed(kb) { return kb >= 1024 ? (kb / 1024).toFixed(1) + " MB/s" : kb + " KB/s" }
    function run(cmd) { Quickshell.execDetached(cmd) }
    function sh(script) { Quickshell.execDetached(["sh", "-c", script]) }

    // ---------- окна (от ssabitov-wm) ----------
    property var windows: []
    readonly property var visibleIds: windows.filter(w => w.vis && !w.fs && w.dh > 0).map(w => w.id)
    function win(id) { for (const w of windows) if (w.id === id) return w; return null }
    // окна приложения: сравниваем по имени (объекты, прошедшие через Repeater, — копии, «===» для них не работает)
    function appWindows(app) {
        if (!app) return []
        return windows.filter(w => {
            const a = appById(w.app, w.title)
            if (a) return a.name === app.name
            return (app.ids || []).some(i => i.toLowerCase() === (w.app || "").toLowerCase())
        })
    }
    function swaymsg(cmd) { run(["swaymsg", cmd]) }
    function focusWindow(w) {
        if (w.min) swaymsg("[con_id=" + w.id + "] scratchpad show, floating enable, focus")
        else swaymsg("[con_id=" + w.id + "] focus")
    }
    function closeWindow(id) { swaymsg("[con_id=" + id + "] kill") }
    function minimizeWindow(id) { swaymsg("[con_id=" + id + "] move scratchpad") }
    function maximizeWindow(id) { run(["ssabitov-winctl", "toggle-id", "" + id]) }
    function fullscreenWindow(id) { swaymsg("[con_id=" + id + "] fullscreen toggle") }

    // ---------- снимок экрана для миниатюр окон (Alt+Tab, обзор) ----------
    readonly property string snapFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/ssabitov-snap.ppm"
    property int snapTick: 0
    property bool snapOk: false
    property var snapThen: null
    function snap(then) {
        if (snapProc.running) return
        snapThen = then
        snapProc.running = true
    }

    // ---------- обои ----------
    readonly property string defaultWall: "/usr/share/backgrounds/ssabitov/default.png"
    property string wallpaper: defaultWall
    property var wallpapers: []
    function setWallpaper(path) {
        wallpaper = path
        run(["sh", "-c", 'mkdir -p "$HOME/.config/ssabitov" && printf "%s" "$1" > "$HOME/.config/ssabitov/wallpaper"', "sh", path])
    }
    function refreshWallpapers() { scanWalls.acc = []; scanWalls.thumbs = {}; scanWalls.running = true }
    function isVideo(p) { return /\.(mp4|webm|mkv|mov|m4v)$/i.test(p || "") }
    property var wallThumbs: ({})         // видео → картинка-миниатюра
    function wallThumb(p) { return isVideo(p) ? (wallThumbs[p] || "") : p }
    // картинка для фона панелей (Launchpad, обзор окон): у видеообоев — их кадр
    readonly property string wallStill: isVideo(wallpaper) ? (wallThumbs[wallpaper] || "") : wallpaper
    onWallpaperChanged: if (isVideo(wallpaper) && !wallThumbs[wallpaper]) { thumbOne.acc = []; thumbOne.running = true }
    Process {
        id: thumbOne
        property var acc: []
        command: ["ssabitov-thumb", st.wallpaper]
        stdout: SplitParser { onRead: data => thumbOne.acc.push(data) }
        onExited: {
            const m = Object.assign({}, st.wallThumbs)
            for (const l of thumbOne.acc) { const p = l.split("\t"); if (p.length >= 2) m[p[0]] = p[1] }
            st.wallThumbs = m
        }
    }
    // карусель обоев: каждые N минут — случайные другие обои (только картинки, видео — по выбору)
    Timer {
        id: carousel
        running: Theme.opt("wallRotate", false) && !st.locked
        repeat: true
        interval: Math.max(1, Theme.opt("wallInterval", 15)) * 60000
        onRunningChanged: if (running && st.wallpapers.length === 0) st.refreshWallpapers()
        onTriggered: st.nextWallpaper()
    }
    function nextWallpaper() {
        const vids = Theme.opt("wallRotateVideo", false)
        const pool = wallpapers.filter(p => p !== wallpaper && (vids || !isVideo(p)))
        if (pool.length === 0) { refreshWallpapers(); return }
        setWallpaper(pool[Math.floor(Math.random() * pool.length)])
    }

    // ---------- звук / яркость ----------
    property int volume: 50
    property bool muted: false
    property var sinks: []
    property string defaultSink: ""
    property bool hasBacklight: false
    property int brightness: 100
    function setVolume(v) {
        volume = Math.max(0, Math.min(100, Math.round(v)))
        if (muted && volume > 0) { muted = false; run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"]) }
        run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", volume + "%"])
    }
    function toggleMute() { muted = !muted; run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", muted ? "1" : "0"]) }
    function setBrightness(v) {
        if (!hasBacklight) return
        brightness = Math.max(3, Math.min(100, Math.round(v)))
        run(["brightnessctl", "-q", "set", brightness + "%"])
    }
    function setSink(name) { defaultSink = name; run(["pactl", "set-default-sink", name]); Qt.callLater(refreshVolume) }
    function refreshVolume() { volProc.running = true }
    function refreshSinks() { sinkProc.acc = []; sinkProc.running = true }
    function refreshBrightness() { briProc.running = true }

    // ---------- сеть ----------
    property bool wifiOn: true
    property bool wifiDevice: false
    property bool ethConnected: false
    property string wifiConnected: ""
    property var wifiList: []
    property string wifiAsk: ""
    property bool wifiBusy: false
    function refreshWifi() { wifiScan.acc = []; wifiScan.running = true }
    function connectWifi(ssid, secure, pw) {
        wifiBusy = true
        wifiConn.target = ssid
        wifiConn.command = secure && pw !== "" ? ["nmcli", "dev", "wifi", "connect", ssid, "password", pw]
                                               : ["nmcli", "dev", "wifi", "connect", ssid]
        wifiConn.running = true
    }
    function setWifi(on) { wifiOn = on; run(["nmcli", "radio", "wifi", on ? "on" : "off"]); Qt.callLater(refreshWifi) }

    // ---------- bluetooth ----------
    property bool btAdapter: false
    property bool btChecked: false
    property bool btOn: false
    property var btDevices: []
    property bool btScanning: false
    property string btBusy: ""
    function refreshBt(scan) { btProc.acc = []; btProc.running = true; if (scan && btOn && !btScanning) { btScanning = true; btScan.running = true } }
    function setBt(on) {
        if (!btAdapter) return
        btOn = on
        btPower.command = ["sh", "-c", "rfkill unblock bluetooth 2>/dev/null; bluetoothctl power " + (on ? "on" : "off")]
        btPower.running = true
    }
    function btToggleDevice(d) {
        btBusy = d.mac
        btAct.label = d.connected ? "Отключено: " + d.name : "Подключено: " + d.name
        btAct.command = ["ssabitov-bt", d.connected ? "disconnect" : "connect", d.mac]
        btAct.running = true
    }

    // ---------- обновления ----------
    property int updatesCount: -1
    property bool updatesChecking: false
    function checkUpdates() { if (isLive) return; updatesChecking = true; updCheck.running = true }

    // ---------- будильники из приложения «Часы» (срабатывают, даже если оно закрыто) ----------
    property var alarms: []
    property string alarmFired: ""
    FileView {
        path: st.home + "/.local/share/ssabitov/sandbox/clock/alarms.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { st.alarms = JSON.parse(text()) } catch (e) { st.alarms = [] } }
    }
    Timer {
        interval: 10000; running: st.alarms.length > 0; repeat: true
        onTriggered: {
            const n = new Date(), key = n.getHours() + ":" + n.getMinutes() + ":" + n.toDateString()
            const wd = n.getDay() === 0 ? 7 : n.getDay()
            for (const a of st.alarms) {
                if (!a.on || a.h !== n.getHours() || a.m !== n.getMinutes()) continue
                if (a.days && a.days.length && a.days.indexOf(wd) === -1) continue
                if (st.alarmFired === key + a.id) continue
                st.alarmFired = key + a.id
                st.notify("⏰ " + (a.label || "Будильник"), twoDigits(a.h) + ":" + twoDigits(a.m), "", "Часы")
                st.run(["sh", "-c", 'for i in 1 2 3 4 5; do pw-play "$1" 2>/dev/null || paplay "$1"; sleep 0.6; done', "sh", "/usr/share/ssabitov/sounds/alarm.wav"])
                // одноразовый будильник выключается
                if (!a.days || a.days.length === 0)
                    st.run(["sh", "-c", 'f="$1"; t="$f.tmp"; jq --arg id "$2" \'map(if .id == $id then .on = false else . end)\' "$f" > "$t" && mv "$t" "$f"', "sh", st.home + "/.local/share/ssabitov/sandbox/clock/alarms.json", a.id])
            }
        }
    }
    function twoDigits(v) { return v < 10 ? "0" + v : "" + v }

    // ---------- уведомления ----------
    // «Не беспокоить» хранится в settings.json, чтобы «Настройки» и панель были согласованы
    property bool dnd: Theme.opt("dnd", false)
    Connections { target: Theme; function onCfgChanged() { st.dnd = Theme.opt("dnd", false) } }
    function setDnd(v) { dnd = v; saveCfg("dnd", v) }
    function saveCfg(k, v) {
        Quickshell.execDetached(["sh", "-c", 'f="$HOME/.config/ssabitov/settings.json"; t="$f.tmp"; [ -s "$f" ] || echo "{}" > "$f"; jq --arg k "$1" --argjson v "$2" \'.[$k]=$v\' "$f" > "$t" && mv "$t" "$f"', "sh", k, JSON.stringify(v)])
    }
    // несколько настроек одной записью (иначе параллельные записи теряют друг друга)
    function saveCfgMany(obj) {
        Quickshell.execDetached(["sh", "-c", 'f="$HOME/.config/ssabitov/settings.json"; t="$f.tmp"; [ -s "$f" ] || echo "{}" > "$f"; jq --argjson o "$1" \'. + $o\' "$f" > "$t" && mv "$t" "$f"', "sh", JSON.stringify(obj)])
    }

    // ---------- игровой режим ----------
    // вкл: процессор performance, фоновые обновления на паузу, без анимаций и уведомлений,
    //      видеообои на паузу, игры и программы запускаются через gamemoderun + MangoHud
    property bool gameMode: false
    function setGameMode(on) {
        if (on === gameMode) return
        gameMode = on
        if (on) {
            saveCfgMany({ gameMode: true, gmPrevMotion: Theme.reduceMotion, gmPrevDnd: dnd, reduceMotion: true, dnd: true })
            dnd = true
            run(["sudo", "-n", "/usr/local/bin/ssabitov-root", "gamemode", "on"])
            toast("Игровой режим включён — максимум производительности")
        } else {
            const pm = Theme.opt("gmPrevMotion", false), pd = Theme.opt("gmPrevDnd", false)
            saveCfgMany({ gameMode: false, reduceMotion: pm, dnd: pd })
            dnd = pd
            run(["sudo", "-n", "/usr/local/bin/ssabitov-root", "gamemode", "off"])
            toast("Игровой режим выключен")
        }
    }

    // в полноэкранной игре всплывающие уведомления не показываются
    readonly property bool fullscreenActive: windows.some(w => w.fs && w.vis && !w.min)
    property var history: []            // центр уведомлений
    property var popups: []             // всплывающие сейчас
    property int nid: 1
    function notify(title, body, icon, app) {
        const n = { id: nid++, title: title || "", body: body || "", icon: icon || "", app: app || "Ssabitov", time: new Date() }
        history = [n].concat(history).slice(0, 60)
        if (!dnd && !locked && !(fullscreenActive && Theme.opt("gameDnd", true))) {
            popups = popups.concat([n]).slice(-3)
            if (Theme.opt("sounds", true)) run(["ssabitov-sound", "notify"])
            dismissLater(n.id)
        }
    }
    function toast(text) { notify(text, "", "", "Ssabitov") }
    function dismissPopup(id) { popups = popups.filter(p => p.id !== id) }
    function removeHistory(id) { history = history.filter(p => p.id !== id) }
    function clearHistory() { history = [] }
    function dismissLater(id) {
        const t = Qt.createQmlObject('import QtQuick; Timer { interval: 4500; running: true }', st)
        t.triggered.connect(() => { st.dismissPopup(id); t.destroy() })
    }

    // ---------- OSD (громкость / яркость) ----------
    property string osdKind: ""
    property int osdValue: 0
    property int osdTick: 0
    function osd(kind, value) { osdKind = kind; osdValue = value; osdTick++ }

    // ---------- контекстное меню и диалоги ----------
    property real menuX: 0
    property real menuY: 0
    property var menuItems: []
    property var menuHandler: null
    function showMenu(x, y, items, handler) { menuX = x; menuY = y; menuItems = items; menuHandler = handler; panel = "ctx" }
    function menuPick(action) { const h = menuHandler; panel = ""; if (h) h(action) }

    property string dlgTitle: ""
    property string dlgText: ""
    property string dlgOk: "OK"
    property bool dlgDanger: false
    property bool dlgInput: false
    property string dlgValue: ""
    property var dlgHandler: null
    function confirm(title, text, ok, danger, handler) {
        dlgTitle = title; dlgText = text; dlgOk = ok; dlgDanger = danger; dlgInput = false; dlgHandler = handler; panel = "confirm"
    }
    function ask(title, text, value, ok, handler) {
        dlgTitle = title; dlgText = text; dlgOk = ok; dlgDanger = false; dlgInput = true; dlgValue = value; dlgHandler = handler; panel = "confirm"
    }
    function dlgAccept(value) { const h = dlgHandler; panel = ""; if (h) h(value) }

    // ---------- приложения ----------
    // ids — app_id/class окна (для точки «запущено»), cmd — команда (null = пока для вида)
    readonly property var apps: [
        { name: "Light",       icon: "light",                    ids: ["org.ssabitov.Light", "ssabitov-light", "light"], cmd: ["ssabitov-browser"] },
        { name: "Файлы",       icon: "folder-download",          title: "Файлы",              cmd: ["ssabitov-run", "files"] },
        { name: "Терминал",    icon: "utilities-terminal",       ids: ["foot", "footclient"], cmd: ["foot"] },
        { name: "Фото",        icon: "multimedia-photo-viewer",  title: "Просмотр",           cmd: ["ssabitov-run", "viewer"], hidden: true },
        { name: "Музыка",      icon: "multimedia-audio-player",  title: "Музыка",             cmd: ["ssabitov-run", "music"] },
        { name: "Заметки",     icon: "gnote",                    title: "Заметки",            cmd: ["ssabitov-run", "notes"] },
        { name: "Калькулятор", icon: "accessories-calculator",   title: "Калькулятор",        cmd: ["ssabitov-run", "calc"] },
        { name: "Часы",        icon: "org.gnome.clocks",         title: "Часы",               cmd: ["ssabitov-run", "clock"] },
        { name: "Погода",      icon: "weather",                  title: "Погода",             cmd: ["ssabitov-run", "weather"] },
        { name: "Мониторинг",  icon: "utilities-system-monitor", title: "Мониторинг системы", cmd: ["ssabitov-run", "monitor"] },
        { name: "Настройки",   icon: "preferences-system",       title: "Настройки",          ids: ["ssabitov-settings"], cmd: ["ssabitov-settings"] },
        { name: "Store",       icon: "system-software-install",  title: "Ssabitov Store",     cmd: ["ssabitov-store"] },
        { name: "Установка",   icon: "system-os-installer",      title: "Установка Ssabitov", cmd: ["ssabitov-installer"], liveOnly: true }
    ]
    // служебные ярлыки системных пакетов (на случай, если пакет появится в будущей версии Arch)
    readonly property var junk: /^(lftp|stoken|com\.github\.cernekee\.stoken|qphotorec|gvim|vim|nvim|htop|btop|xterm|uxterm|avahi|bssh|bvnc|qv4l2|qvidcap|lstopo|nm-connection-editor|gcr-|org\.gnome\.extensions|cmake-gui|jconsole|jshell|assistant|designer|linguist|qdbusviewer|org\.qt\.|winecfg|wine|electron|satty|com\.gabm\.satty|foot|org\.codeberg\.dnkl\.|ibus|org\.freedesktop\.ibus|yad-|zenity)/
    // программы, поставленные из Store (pacman/Flatpak): берём их ярлыки .desktop
    // Программы, поставленные из Store (pacman / Flatpak / веб-приложения / Wine).
    // Список собирает ssabitov-apps: он видит ярлыки сразу после установки и находит
    // оригинальные значки программ. Обновляется: при старте, после установки из Store,
    // при открытии Launchpad и раз в 2 минуты (дёшево: доли секунды).
    property var extList: []
    function refreshApps() { if (!appsProc.running) appsProc.running = true }
    Process {
        id: appsProc
        command: ["ssabitov-apps"]
        property var acc: []
        onRunningChanged: if (running) acc = []
        stdout: SplitParser { onRead: l => appsProc.acc.push(l) }
        onExited: {
            const out = [], seen = {}
            for (const a of st.apps) seen[a.name.toLowerCase()] = true
            for (const l of appsProc.acc) {
                const p = l.split("\t")
                if (p.length < 4) continue
                const id = p[0], l0 = id.toLowerCase(), n = (p[1] || id).trim()
                if (l0.indexOf("ssabitov") === 0 || l0 === "light" || l0.indexOf("org.ssabitov") === 0) continue
                if (st.junk.test(l0)) continue
                if (n === "" || seen[n.toLowerCase()]) continue
                seen[n.toLowerCase()] = true
                out.push({ name: n, icon: p[2] || "", ids: [id, l0, p[5] || ""].filter(x => x !== ""),
                           entry: { path: p[3] }, ext: true, kw: (p[4] || "").toLowerCase() })
            }
            out.sort((x, y) => x.name.localeCompare(y.name))
            if (JSON.stringify(out.map(x => x.ids[0] + x.icon)) !== JSON.stringify(st.extList.map(x => x.ids[0] + x.icon))) st.extList = out
        }
    }
    Timer { interval: 120000; running: true; repeat: true; triggeredOnStart: true; onTriggered: st.refreshApps() }
    readonly property var extApps: extList
    readonly property var allApps: apps.concat(extApps)
    readonly property var dock: ["Light", "Файлы", "Терминал", "Store", "Настройки"]
    property var installed: ({})          // имя команды → true, если установлена
    function app(name) { for (const a of allApps) if (a.name === name) return a; return null }
    function appById(id, title) {
        const l = (id || "").toLowerCase()
        if (l.indexOf("quickshell") !== -1) {      // встроенные приложения узнаём по заголовку окна
            const t = (title || "").replace(/^.* — /, "")
            for (const a of apps) if (a.title && (a.title === title || a.title === t)) return a
            return null
        }
        for (const a of allApps) if ((a.ids || []).some(i => i.toLowerCase() === l)) return a
        return null
    }
    function isInstalled(a) { return !!(a && (a.entry || a.cmd && (installed[a.cmd[0]] || a.cmd[0].indexOf("ssabitov") === 0))) }
    function checkInstalled() { instProc.acc = []; instProc.running = true }

    signal launched(string name)
    function launch(a) {
        if (!a) return
        if (a.action === "wall") { show("wall"); return }
        if (a.action === "settings") { show("cc"); return }
        if (a.action === "about") { show("about"); return }
        if (a.action === "notif") { show("notif"); return }
        close()
        const w = appWindows(a)
        if (w.length > 0) { focusWindow(w.find(x => x.focused) || w[0]); return }
        if (a.entry) {
            // gio запускает ярлык по всем правилам .desktop (Flatpak, веб-приложения, Wine)
            if (gameMode) run(["env", "MANGOHUD=1", "gamemoderun", "gio", "launch", a.entry.path])
            else run(["gio", "launch", a.entry.path])
            launched(a.name); return
        }
        if (a.cmd && (installed[a.cmd[0]] || a.cmd[0] === "foot" || a.cmd[0].indexOf("ssabitov") === 0)) { run(a.cmd); launched(a.name); return }
        toast(a.name + " ещё не установлено")
    }
    function uninstall(a) {
        if (a && a.entry) { run(["ssabitov-store", "installed"]); close(); return }
        if (!isInstalled(a)) { toast(a.name + " не установлено — удалять нечего"); return }
        confirm("Удалить " + a.name + "?", "Приложение будет полностью удалено из системы вместе с ненужными зависимостями. Понадобится пароль.",
                "Удалить", true, () => { st.run(["foot", "sudo", "ssabitov-app", "remove", a.cmd[0]]) })
    }

    // ---------- рабочий стол ----------
    property var deskItems: []            // {file, type: app|dir|file, name, icon, exec}
    property var deskPos: ({})            // file → [x, y]
    function saveDeskPos() {
        run(["sh", "-c", 'mkdir -p "$HOME/.config/ssabitov" && printf "%s" "$1" > "$HOME/.config/ssabitov/desktop.json"', "sh", JSON.stringify(deskPos)])
    }
    function setDeskPos(file, x, y) { const p = Object.assign({}, deskPos); p[file] = [Math.round(x), Math.round(y)]; deskPos = p }
    function refreshDesk() { deskProc.acc = []; deskProc.running = true }
    function addShortcut(a, x, y) {
        const file = a.name.replace(/[^\wА-Яа-яЁё .-]/g, "") + ".desktop"
        setDeskPos(file, x, y); saveDeskPos()
        const exec = a.cmd ? a.cmd.join(" ") : ("ssabitov-shell open " + a.name)
        run(["sh", "-c", 'mkdir -p "$HOME/Desktop" && printf "[Desktop Entry]\\nType=Application\\nName=%s\\nExec=%s\\nIcon=%s\\n" "$2" "$3" "$4" > "$HOME/Desktop/$1"',
             "sh", file, a.name, exec, a.logo ? "ssabitov-logo" : a.icon])
        toast(a.name + " — ярлык на рабочем столе")
    }
    function openDeskItem(it) {
        if (it.type === "app") {
            const a = app(it.name)
            if (a && it.exec.indexOf("ssabitov-shell open") === 0) { launch(a); return }
            // ярлык запускает только команду известного приложения; чужой ярлык — после подтверждения
            const known = apps.some(x => x.cmd && x.cmd.join(" ") === it.exec.trim())
            if (known) { run(["sh", "-c", it.exec]); return }
            confirm("Запустить ярлык «" + it.name + "»?", "Этот ярлык создан не системой и выполнит команду:\n" + it.exec.substring(0, 200) + "\nЗапускайте только если доверяете ему.", "Запустить", true,
                    () => st.run(["sh", "-c", it.exec]))
        } else run(["ssabitov-open", deskDir + "/" + it.file])
    }
    function deleteDeskItems(files) {
        const shortcuts = files.filter(f => f.endsWith(".desktop"))
        const other = files.filter(f => !f.endsWith(".desktop"))
        const go = () => {
            for (const f of shortcuts) st.run(["rm", "-f", st.deskDir + "/" + f])
            for (const f of other) st.run(["gio", "trash", st.deskDir + "/" + f])
            const p = Object.assign({}, st.deskPos); for (const f of files) delete p[f]; st.deskPos = p; st.saveDeskPos()
        }
        if (other.length === 0) go()
        else confirm("Переместить в корзину?", other.length === 1 ? "«" + other[0] + "» будет перемещён в корзину." : "Объектов: " + other.length + ". Их можно будет восстановить из корзины.", "В корзину", true, go)
    }
    function newFolder(x, y) {
        let n = "Новая папка", i = 2
        const names = deskItems.map(d => d.file)
        while (names.indexOf(n) !== -1) n = "Новая папка " + (i++)
        setDeskPos(n, x, y); saveDeskPos()
        run(["mkdir", "-p", deskDir + "/" + n])
    }
    function renameDesk(file, newName) {
        if (!newName || newName === file || newName.indexOf("/") !== -1) return
        const p = Object.assign({}, deskPos); if (p[file]) { p[newName] = p[file]; delete p[file] }; deskPos = p; saveDeskPos()
        run(["mv", "-n", deskDir + "/" + file, deskDir + "/" + newName])
    }

    // =================================================================
    //  Процессы
    // =================================================================
    Process {
        id: snapProc
        command: ["grim", "-t", "ppm", st.snapFile]
        onExited: code => {
            st.snapOk = code === 0
            if (code === 0) st.snapTick++
            const f = st.snapThen; st.snapThen = null
            if (f) f()
        }
    }
    Process {
        command: ["sh", "-c", "test -d /run/archiso && echo LIVE; sed -n 2p /etc/ssabitov/user 2>/dev/null; getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data === "LIVE") st.isLive = true
                else if (data.trim() !== "" && st.userName === "Ssabitov") st.userName = data.trim()
            }
        }
    }

    Process {
        id: stats
        // один постоянный процесс, строка раз в 3 с (раньше — новый скрипт каждые 3 с); на экране блокировки не работает
        command: ["/usr/local/bin/ssabitov-stats", "3"]
        running: !st.locked
        stdout: SplitParser {
            onRead: data => {
                const p = data.split("|")
                if (p.length < 7) return
                st.cpu = +p[0]; st.ram = +p[1]; st.ssd = +p[2]; st.rx = +p[3]; st.tx = +p[4]
                st.battery = +p[5]; st.charging = p[6] === "Charging" || p[6] === "Full"
                const h = st.cpuHistory.slice(1); h.push(st.cpu); st.cpuHistory = h
            }
        }
    }

    // окна и раскладка — постоянный поток событий
    Process {
        id: wm
        command: ["/usr/local/bin/ssabitov-wm"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data.startsWith("W ")) { try { st.windows = JSON.parse(data.slice(2)) } catch (e) {} }
                else if (data.startsWith("L ")) {
                    const l = data.slice(2).toLowerCase()
                    st.layout = l.indexOf("russian") !== -1 || l.indexOf("рус") !== -1 ? "RU" : "EN"
                }
            }
        }
        onExited: wmRestart.start()
    }
    Timer { id: wmRestart; interval: 2000; onTriggered: wm.running = true }

    Process {
        id: scanWalls
        property var acc: []
        property var thumbs: ({})
        command: ["sh", "-c", 'mkdir -p "$HOME/Pictures/Wallpapers"; ls -1d /usr/share/backgrounds/ssabitov/* "$HOME"/Pictures/Wallpapers/* 2>/dev/null | grep -iE "\\.(png|jpe?g|webp|mp4|webm|mkv|mov|m4v)$" | grep -v "/lock\\.png$" | while IFS= read -r f; do case "$f" in *.[mM][pP]4|*.[wW][eE][bB][mM]|*.[mM][kK][vV]|*.[mM][oO][vV]|*.[mM]4[vV]) ssabitov-thumb "$f" | sed "s/^/V\t/" ;; *) printf "I\t%s\n" "$f" ;; esac; done']
        stdout: SplitParser {
            onRead: data => {
                const p = data.split("\t")
                if (p[0] === "I") scanWalls.acc.push(p[1])
                else if (p[0] === "V" && p.length >= 3) { scanWalls.acc.push(p[1]); scanWalls.thumbs[p[1]] = p[2] }
            }
        }
        onExited: { st.wallThumbs = scanWalls.thumbs; st.wallpapers = scanWalls.acc.slice() }
    }
    FileView {
        path: st.home + "/.config/ssabitov/wallpaper"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const t = text().trim(); if (t !== "") st.wallpaper = t }
    }

    Process {
        id: aboutProc
        property var acc: []
        command: ["sh", "-c", 'uname -r; grep -m1 "model name" /proc/cpuinfo | cut -d: -f2 | sed "s/^ //"; awk "/MemTotal/{printf \\"%.1f ГБ\\n\\", \\$2/1048576}" /proc/meminfo; df -h / | awk "NR==2{print \\$2}"; lspci 2>/dev/null | grep -m1 -iE "vga|3d" | sed "s/.*: //"']
        onRunningChanged: if (running) acc = []
        stdout: SplitParser { onRead: data => aboutProc.acc.push(data) }
        onExited: st.about = aboutProc.acc.slice()
    }

    // звук
    Process {
        id: volProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const m = data.match(/([0-9.]+)/)
                if (m) st.volume = Math.round(+m[1] * 100)
                st.muted = data.indexOf("MUTED") !== -1
            }
        }
    }
    Process {
        id: sinkProc
        property var acc: []
        command: ["sh", "-c", "pactl get-default-sink 2>/dev/null; echo ---; pactl -f json list sinks 2>/dev/null"]
        stdout: SplitParser { onRead: data => sinkProc.acc.push(data) }
        onExited: {
            const a = sinkProc.acc, i = a.indexOf("---")
            if (i < 0) { st.sinks = []; return }
            st.defaultSink = (a[0] || "").trim()
            try {
                const j = JSON.parse(a.slice(i + 1).join(""))
                st.sinks = j.map(x => ({ name: x.name, desc: x.description || x.name }))
            } catch (e) { st.sinks = [] }
        }
    }
    // яркость
    Process {
        id: briProc
        command: ["sh", "-c", "brightnessctl -l -c backlight -m 2>/dev/null | head -n1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const f = data.split(",")
                if (f.length >= 4 && f[1] === "backlight") { st.hasBacklight = true; st.brightness = parseInt(f[3]) }
            }
        }
    }

    // wi-fi
    Process {
        id: wifiScan
        property var acc: []
        running: true
        command: ["sh", "-c", "nmcli -t -f WIFI g 2>/dev/null | sed 's/^/R:/'; nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | sed 's/^/D:/'; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto 2>/dev/null | sed 's/^/N:/'"]
        stdout: SplitParser { onRead: data => wifiScan.acc.push(data) }
        onExited: {
            let list = [], seen = {}, dev = false, eth = false, cur = ""
            for (const l of wifiScan.acc) {
                if (l.startsWith("R:")) st.wifiOn = l.indexOf("enabled") !== -1 || l.indexOf("включ") !== -1
                else if (l.startsWith("D:")) {
                    const f = l.slice(2).split(":")
                    if (f[0] === "wifi") { dev = true; if (f[1] === "connected") cur = f.slice(2).join(":") }
                    if (f[0] === "ethernet" && f[1] === "connected") eth = true
                } else if (l.startsWith("N:")) {
                    const f = l.slice(2).split(":")
                    const ssid = f.slice(3).join(":").replace(/\\:/g, ":")
                    if (ssid === "" || seen[ssid]) continue
                    seen[ssid] = true
                    list.push({ ssid: ssid, signal: +f[1], secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*" })
                }
            }
            list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal))
            st.wifiList = list; st.wifiDevice = dev; st.ethConnected = eth; st.wifiConnected = cur
        }
    }
    Timer { interval: 40000; running: !st.locked; repeat: true; onTriggered: if (!wifiScan.running) st.refreshWifi() }
    Process {
        id: wifiConn
        property string target: ""
        onExited: code => {
            st.wifiBusy = false
            if (code === 0) { st.wifiAsk = ""; st.notify("Wi-Fi", "Подключено к сети «" + target + "»", "wifi") }
            else st.notify("Wi-Fi", "Не удалось подключиться к «" + target + "». Проверьте пароль.", "wifi-off")
            st.refreshWifi()
        }
    }

    // bluetooth: сначала проверяем, есть ли вообще адаптер
    Process {
        id: btProc
        property var acc: []
        running: true
        command: ["sh", "-c", "if [ -z \"$(bluetoothctl list 2>/dev/null)\" ]; then echo A:none; exit 0; fi; echo A:yes; bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo P:on || echo P:off; bluetoothctl devices Connected 2>/dev/null | sed 's/^/C:/'; bluetoothctl devices 2>/dev/null | sed 's/^/D:/'"]
        stdout: SplitParser { onRead: data => btProc.acc.push(data) }
        onExited: {
            let con = {}, list = []
            st.btChecked = true
            for (const l of btProc.acc) {
                if (l === "A:none") { st.btAdapter = false; st.btOn = false; st.btDevices = []; return }
                if (l === "A:yes") st.btAdapter = true
                if (l === "P:on") st.btOn = true
                if (l === "P:off") st.btOn = false
                const m = l.match(/^([CD]):Device ([0-9A-Fa-f:]{17}) (.*)$/)
                if (!m) continue
                if (m[1] === "C") con[m[2]] = true
                else list.push({ mac: m[2], name: m[3], connected: false })
            }
            for (const d of list) d.connected = !!con[d.mac]
            list.sort((a, b) => b.connected - a.connected)
            st.btDevices = list
        }
    }
    Process { id: btPower; onExited: st.refreshBt(false) }
    Process {
        id: btScan
        command: ["bluetoothctl", "--timeout", "12", "scan", "on"]
        onExited: { st.btScanning = false; st.refreshBt(false) }
    }
    Timer { interval: 2500; running: btScan.running; repeat: true; onTriggered: if (!btProc.running) st.refreshBt(false) }
    Process {
        id: btAct
        property string label: ""
        onExited: code => {
            st.btBusy = ""
            st.notify("Bluetooth", code === 0 ? label : "Не удалось. Включите на устройстве режим сопряжения.", "bluetooth")
            st.refreshBt(false); Qt.callLater(st.refreshSinks)
        }
    }

    // обновления
    Process {
        id: updCheck
        command: ["sh", "-c", "checkupdates 2>/dev/null | wc -l"]
        property int prev: -1
        stdout: SplitParser { onRead: data => st.updatesCount = +data }
        onExited: {
            st.updatesChecking = false
            if (st.updatesCount > 0 && st.updatesCount !== prev)
                st.notify("Доступны обновления", "Новых версий: " + st.updatesCount + ". Откройте Настройки → Обновления.", "refresh", "Обновления")
            prev = st.updatesCount
        }
    }
    // автоматическая проверка: через 3 минуты после входа и затем каждые 6 часов
    Timer {
        interval: 3 * 60 * 1000; running: !st.isLive && Theme.opt("autoUpdates", true); repeat: true
        onTriggered: { st.checkUpdates(); interval = 6 * 60 * 60 * 1000 }
    }

    // какие приложения реально установлены
    Process {
        id: instProc
        property var acc: []
        command: ["sh", "-c", "for c in " + st.apps.filter(a => a.cmd).map(a => a.cmd[0]).join(" ") + "; do command -v \"$c\" >/dev/null 2>&1 && echo \"$c\"; done"]
        running: true
        stdout: SplitParser { onRead: data => instProc.acc.push(data) }
        onExited: { let m = {}; for (const c of instProc.acc) m[c] = true; st.installed = m }
    }

    // рабочий стол: список файлов + слежение за папкой
    Process {
        id: deskProc
        property var acc: []
        running: true
        command: ["/usr/local/bin/ssabitov-desktop", "list"]
        stdout: SplitParser { onRead: data => deskProc.acc.push(data) }
        onExited: {
            let items = []
            for (const l of deskProc.acc) {
                const f = l.split("\t")
                if (f.length < 5) continue
                items.push({ type: f[0], file: f[1], name: f[2], icon: f[3], exec: f[4] })
            }
            st.deskItems = items
        }
    }
    Process {
        id: deskWatch
        running: true
        command: ["/usr/local/bin/ssabitov-desktop", "watch"]
        stdout: SplitParser { onRead: data => deskDebounce.restart() }
        onExited: deskWatchRestart.start()
    }
    Timer { id: deskWatchRestart; interval: 3000; onTriggered: deskWatch.running = true }
    Timer { id: deskDebounce; interval: 180; onTriggered: st.refreshDesk() }
    FileView {
        path: st.home + "/.config/ssabitov/desktop.json"
        onLoaded: { try { st.deskPos = JSON.parse(text()) } catch (e) {} }
    }
}
