// =====================================================================
//  Ssabitov Shell 0.3 "Sunset"
//  Панель • Док • Лаунчер • Пункт управления • Обои • Уведомления
//  Quickshell / QML. Работает в Hyprland и в Sway.
// =====================================================================
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    // ---------------- оформление ----------------
    readonly property string uiFont: "Inter"
    readonly property color fg: "#ffffff"
    readonly property color dim: "#c9cfdd"
    readonly property color panelBg: "#eb1c1e26"
    readonly property color accent: "#ff6a1a"
    readonly property color blue: "#0a84ff"
    readonly property string assets: "file:///usr/share/ssabitov/"
    readonly property string defaultWall: "/usr/share/backgrounds/ssabitov/default.png"
    readonly property string fallbackWall: "/usr/share/backgrounds/ssabitov/sunset.png"

    readonly property string home: Quickshell.env("HOME")
    readonly property bool isSway: (Quickshell.env("SWAYSOCK") || "") !== ""

    // плавный «пружинный» выход (как в macOS)
    function backOut(p) { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2) }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    // ---------------- состояние ----------------
    property string wallpaper: defaultWall
    property var wallpapers: []

    property bool launcherOpen: false
    property bool ccOpen: false
    property bool menuOpen: false
    property bool wallOpen: false
    property bool aboutOpen: false
    property bool powerOpen: false

    // прогресс анимаций 0..1
    property real launcherT: launcherOpen ? 1 : 0
    property real ccT: ccOpen ? 1 : 0
    property real menuT: menuOpen ? 1 : 0
    property real wallT: wallOpen ? 1 : 0
    property real aboutT: aboutOpen ? 1 : 0
    property real powerT: powerOpen ? 1 : 0
    Behavior on launcherT { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    Behavior on ccT    { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on menuT  { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on wallT  { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on aboutT { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on powerT { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    readonly property bool overlayVisible: launcherT + ccT + menuT + wallT + aboutT + powerT > 0.002

    // анимация появления рабочего стола при входе
    property real bootT: 0
    NumberAnimation on bootT { from: 0; to: 1; duration: 1100; easing.type: Easing.OutCubic }

    property bool isLive: false
    property string userName: "Ssabitov"
    property string ccPage: "main"          // main | wifi | sound | bt
    onCcOpenChanged: if (!ccOpen) ccPage = "main"

    // Wi-Fi
    property var wifiList: []
    property string wifiConnected: ""
    property bool wifiDevice: false
    property bool ethConnected: false
    property string wifiAsk: ""             // сеть, для которой вводится пароль
    property bool wifiBusy: false
    // звук
    property var sinks: []
    property string defaultSink: ""
    property bool muted: false
    // bluetooth
    property var btDevices: []
    property bool btScanning: false
    // обновления
    property int updatesCount: -1           // -1 = не проверяли
    property bool updatesChecking: false

    function openPage(pg) {
        ccPage = pg
        if (pg === "wifi") { wifiScan.acc = []; wifiScan.running = true }
        if (pg === "sound") { sinkProc.acc = []; sinkProc.running = true }
        if (pg === "bt") refreshBt()
    }
    function refreshBt() { btProc.acc = []; btProc.running = true }
    function connectWifi(ssid, secure, pw) {
        wifiBusy = true
        wifiConn.target = ssid
        wifiConn.command = secure && pw !== "" ? ["nmcli", "dev", "wifi", "connect", ssid, "password", pw]
                                               : ["nmcli", "dev", "wifi", "connect", ssid]
        wifiConn.running = true
    }

    property bool wifiOn: true
    property bool btOn: true
    property bool dnd: false
    property bool recording: false
    property int volume: 60
    property int brightness: 80

    property int cpu: 0
    property int ram: 0
    property int ssd: 0
    property int rx: 0
    property int tx: 0
    property var cpuHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var about: []

    property string toastText: ""
    property bool toastShown: false
    property real toastT: toastShown ? 1 : 0
    Behavior on toastT { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }

    function closeAll() {
        launcherOpen = false; ccOpen = false; menuOpen = false
        wallOpen = false; aboutOpen = false; powerOpen = false
    }
    function open(name) {
        const was = root[name]
        closeAll()
        root[name] = !was
        if (name === "wallOpen" && root.wallOpen) refreshWallpapers()
        if (name === "aboutOpen" && root.aboutOpen) aboutProc.running = true
    }
    function toast(t) { toastText = t; toastShown = true; toastTimer.restart() }
    function speed(kb) { return kb >= 1024 ? (kb / 1024).toFixed(1) + " MB/s" : kb + " KB/s" }
    function run(cmd) { Quickshell.execDetached(cmd) }

    function launch(app) {
        if (app.action === "wallpapers") { open("wallOpen"); return }
        if (app.action === "settings")   { open("ccOpen");   return }
        if (app.action === "about")      { open("aboutOpen"); return }
        closeAll()
        if (app.cmd) { run(app.cmd); return }
        toast(app.name + " — скоро в Ssabitov")
    }

    function setWallpaper(path) {
        root.wallpaper = path
        saveWall.command = ["sh", "-c",
            'mkdir -p "$HOME/.config/ssabitov" && printf "%s" "$1" > "$HOME/.config/ssabitov/wallpaper"',
            "sh", path]
        saveWall.running = true
    }
    function refreshWallpapers() { scanWalls.acc = []; scanWalls.running = true }

    // ---------------- приложения ----------------
    // icons — варианты имени иконки в теме (берётся первый найденный)
    readonly property var apps: [
        { name: "Chrome",      icons: ["google-chrome", "chrome", "chromium"],                 cmd: ["google-chrome-stable"] },
        { name: "Firefox",     icons: ["firefox"],                                             cmd: ["firefox"] },
        { name: "Edge",        icons: ["microsoft-edge", "com.microsoft.Edge"],                cmd: null },
        { name: "Opera",       icons: ["opera"],                                               cmd: null },
        { name: "Files",       icons: ["folder-download", "system-file-manager", "folder"], cmd: ["thunar"] },
        { name: "Settings",    icons: ["preferences-system", "systemsettings", "gnome-control-center"], cmd: null, action: "settings" },
        { name: "Terminal",    icons: ["utilities-terminal", "org.gnome.Terminal", "terminal"], cmd: ["ssabitov-term"] },
        { name: "VS Code",     icons: ["visual-studio-code", "code", "vscode"],                 cmd: null },
        { name: "GitHub",      icons: ["github-desktop", "io.github.shiftey.Desktop"],          cmd: null },
        { name: "Store",       icons: ["system-software-install", "org.gnome.Software"],        cmd: null },
        { name: "Camera",      icons: ["camera-app", "cheese", "org.gnome.Snapshot"],             cmd: null },
        { name: "Photos",      icons: ["multimedia-photo-viewer", "org.gnome.Photos", "shotwell"], cmd: null },
        { name: "Music",       icons: ["multimedia-audio-player", "rhythmbox", "elisa"],        cmd: null },
        { name: "Videos",      icons: ["multimedia-video-player", "totem", "org.gnome.Totem"],  cmd: null },
        { name: "Mail",        icons: ["mailspring", "internet-mail", "mail-client"],            cmd: null },
        { name: "Calendar",    icons: ["office-calendar", "org.gnome.Calendar"],                cmd: null },
        { name: "Clock",       icons: ["org.gnome.clocks", "preferences-system-time"],          cmd: null },
        { name: "Maps",        icons: ["marble", "org.gnome.Maps", "maps"],                               cmd: null },
        { name: "Notes",       icons: ["gnote", "org.gnome.Notes", "accessories-text-editor"], cmd: null },
        { name: "Messages",    icons: ["internet-chat", "empathy"],                             cmd: null },
        { name: "Discord",     icons: ["discord"],                                              cmd: null },
        { name: "Spotify",     icons: ["spotify", "spotify-client"],                            cmd: null },
        { name: "Calculator",  icons: ["accessories-calculator", "org.gnome.Calculator"],       cmd: null },
        { name: "Cloud",       icons: ["weather", "folder-cloud", "nextcloud"],                 cmd: null },
        // стр. 2
        { name: "Yandex",      icons: ["yandex-browser", "yandex-browser-beta"],                cmd: null },
        { name: "Telegram",    icons: ["telegram", "org.telegram.desktop"],                     cmd: null },
        { name: "WhatsApp",    icons: ["whatsapp", "whatsapp-for-linux"],                       cmd: null },
        { name: "YouTube",     icons: ["youtube"],                                              cmd: null },
        { name: "Steam",       icons: ["steam"],                                                cmd: null },
        { name: "Monitor",     icons: ["utilities-system-monitor", "gnome-system-monitor"],     cmd: null },
        { name: "Wallpapers",  icons: ["preferences-desktop-wallpaper"],                        cmd: null, action: "wallpapers" },
        { name: "Wine",        icons: ["wine"],                                                 cmd: ["winecfg"] },
        { name: "Archives",    icons: ["file-roller", "org.gnome.FileRoller"],                  cmd: null },
        { name: "Screenshot",  icons: ["applets-screenshooter", "org.gnome.Screenshot"],        cmd: null },
        { name: "Ssabitov",    icons: [], logo: true,                                           cmd: null, action: "about" },
        { name: "Установка",   icons: ["system-os-installer"],                                  cmd: ["ssabitov-term", "sudo", "ssabitov-install"] }
    ]
    readonly property var dockApps: [
        { name: "Chrome",   icons: ["google-chrome", "chrome", "chromium"],            cmd: ["google-chrome-stable"] },
        { name: "Firefox",  icons: ["firefox"],                                        cmd: ["firefox"] },
        { name: "Edge",     icons: ["microsoft-edge", "com.microsoft.Edge"],           cmd: null },
        { name: "Spotify",  icons: ["spotify", "spotify-client"],                      cmd: null },
        { name: "VS Code",  icons: ["visual-studio-code", "code", "vscode"],           cmd: null },
        { name: "Terminal", icons: ["utilities-terminal", "org.gnome.Terminal"],       cmd: ["ssabitov-term"] },
        { name: "Files",    icons: ["folder-download", "system-file-manager"],          cmd: ["thunar"] }
    ]

    // ---------------- процессы ----------------
    Process {
        id: stats
        command: ["/usr/local/bin/ssabitov-stats"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const p = data.split("|")
                if (p.length >= 5) {
                    root.cpu = +p[0]; root.ram = +p[1]; root.ssd = +p[2]
                    root.rx = +p[3]; root.tx = +p[4]
                    const h = root.cpuHistory.slice(1); h.push(root.cpu); root.cpuHistory = h
                }
            }
        }
    }
    Timer { interval: 3000; running: !lockScreen.locked; repeat: true; onTriggered: stats.running = true }

    Process {
        id: scanWalls
        property var acc: []
        command: ["sh", "-c",
            'mkdir -p "$HOME/Pictures/Wallpapers"; ls -1d /usr/share/backgrounds/ssabitov/* "$HOME"/Pictures/Wallpapers/* 2>/dev/null | grep -iE "\\.(png|jpe?g|webp)$"']
        stdout: SplitParser { onRead: data => scanWalls.acc.push(data) }
        onExited: root.wallpapers = scanWalls.acc.slice()
    }
    Process { id: saveWall }

    Process {
        command: ["sh", "-c", "test -d /run/archiso && echo live; head -n2 /etc/ssabitov/user 2>/dev/null | tail -n1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data === "live") root.isLive = true
                else if (data.trim() !== "") root.userName = data.trim()
            }
        }
    }

    // ---- Wi-Fi ----
    Process {
        id: wifiScan
        property var acc: []
        running: true
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | sed 's/^/DEV:/'; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto 2>/dev/null | sed 's/^/NET:/'"]
        stdout: SplitParser { onRead: data => wifiScan.acc.push(data) }
        onExited: {
            let list = [], seen = {}, dev = false, eth = false, cur = ""
            for (const l of wifiScan.acc) {
                if (l.startsWith("DEV:")) {
                    const f = l.slice(4).split(":")
                    if (f[0] === "wifi") { dev = true; if (f[1] === "connected") cur = f.slice(2).join(":") }
                    if (f[0] === "ethernet" && f[1] === "connected") eth = true
                } else if (l.startsWith("NET:")) {
                    const f = l.slice(4).split(":")
                    const ssid = f.slice(3).join(":").replace(/\\:/g, ":")
                    if (ssid === "" || seen[ssid]) continue
                    seen[ssid] = true
                    list.push({ ssid: ssid, signal: +f[1], secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*" })
                }
            }
            list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal))
            root.wifiList = list; root.wifiDevice = dev; root.ethConnected = eth; root.wifiConnected = cur
        }
    }
    Process {
        id: wifiConn
        property string target: ""
        onExited: code => {
            root.wifiBusy = false
            if (code === 0) { root.wifiAsk = ""; root.toast("Подключено к " + target) }
            else root.toast("Не удалось подключиться. Проверьте пароль")
            wifiScan.acc = []; wifiScan.running = true
        }
    }

    // ---- звук ----
    Process {
        id: sinkProc
        property var acc: []
        command: ["sh", "-c", "pactl get-default-sink 2>/dev/null; pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null; pactl -f json list sinks 2>/dev/null"]
        stdout: SplitParser { onRead: data => sinkProc.acc.push(data) }
        onExited: {
            const a = sinkProc.acc
            if (a.length < 2) { root.sinks = []; return }
            root.defaultSink = a[0].trim()
            root.muted = a[1].indexOf("yes") !== -1 || a[1].indexOf("да") !== -1
            try {
                const j = JSON.parse(a.slice(2).join(""))
                root.sinks = j.map(x => ({ name: x.name, desc: x.description || x.name }))
            } catch (e) { root.sinks = [] }
        }
    }

    // ---- bluetooth ----
    Process {
        id: btProc
        property var acc: []
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo P:on || echo P:off; bluetoothctl devices Connected 2>/dev/null | sed 's/^/C:/'; bluetoothctl devices 2>/dev/null | sed 's/^/D:/'"]
        stdout: SplitParser { onRead: data => btProc.acc.push(data) }
        onExited: {
            let con = {}, list = []
            for (const l of btProc.acc) {
                if (l === "P:on") root.btOn = true
                if (l === "P:off") root.btOn = false
                const m = l.match(/^([CD]):Device ([0-9A-F:]{17}) (.*)$/)
                if (!m) continue
                if (m[1] === "C") con[m[2]] = true
                else list.push({ mac: m[2], name: m[3], connected: false })
            }
            for (const d of list) d.connected = !!con[d.mac]
            list.sort((a, b) => b.connected - a.connected)
            root.btDevices = list
        }
    }
    Process {
        id: btScan
        command: ["bluetoothctl", "--timeout", "10", "scan", "on"]
        onExited: { root.btScanning = false; root.refreshBt() }
    }
    Process {
        id: btAct
        property string label: ""
        onExited: code => { root.toast(code === 0 ? label : "Не удалось. Устройство в режиме сопряжения?"); root.refreshBt() }
    }

    // ---- обновления ----
    Process {
        id: updCheck
        command: ["sh", "-c", "checkupdates 2>/dev/null | wc -l"]
        stdout: SplitParser { onRead: data => root.updatesCount = +data }
        onExited: root.updatesChecking = false
    }

    Process {
        id: aboutProc
        property var acc: []
        command: ["sh", "-c",
            'uname -r; grep -m1 "model name" /proc/cpuinfo | cut -d: -f2 | sed "s/^ //"; awk "/MemTotal/{printf \\"%.1f ГБ\\", \\$2/1048576}" /proc/meminfo; echo; df -h / | awk "NR==2{print \\$2}"']
        onRunningChanged: if (running) acc = []
        stdout: SplitParser { onRead: data => aboutProc.acc.push(data) }
        onExited: root.about = aboutProc.acc.slice()
    }

    Process {
        id: volRead
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null"]
        running: true
        stdout: SplitParser {
            onRead: data => { const m = data.match(/([0-9.]+)/); if (m) root.volume = Math.round(+m[1] * 100) }
        }
    }

    // выбранные обои (меняются и командой ssabitov-wallpaper)
    FileView {
        path: root.home + "/.config/ssabitov/wallpaper"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const t = text().trim(); if (t !== "") root.wallpaper = t }
    }

    Timer { id: toastTimer; interval: 2800; onTriggered: root.toastShown = false }
    Timer {
        interval: 3500; running: true
        onTriggered: if (root.isLive) { root.toast("Live-режим: установить систему — меню S → «Установить на диск»"); toastTimer.interval = 6000; toastTimer.restart() }
    }

    // часы: системное время (часовой пояс Asia/Almaty задан в системе)
    SystemClock { id: clock; precision: SystemClock.Seconds }

    LockScreen {
        id: lockScreen
        displayName: root.userName
    }

    IpcHandler {
        target: "shell"
        function lock(): void { root.closeAll(); lockScreen.lock() }
        function launcher(): void { root.open("launcherOpen") }
        function wallpapers(): void { root.open("wallOpen") }
        function control(): void { root.open("ccOpen") }
        function setWallpaper(path: string): void { root.setWallpaper(path) }
    }

    // =================================================================
    //  Компоненты
    // =================================================================

    // Иконка приложения: тема WhiteSur → запасная плитка с буквой
    component AppIcon: Item {
        id: ai
        property var icons: []
        property string label: "?"
        property bool logo: false
        property int size: 48
        property bool triedBundled: false      // своя иконка не нашлась → ищем в теме
        width: size; height: size
        readonly property string src: {
            if (logo) return "file:///usr/share/ssabitov/logo-app.svg"
            if (icons.length > 0 && !triedBundled) return "file:///usr/share/ssabitov/apps/" + icons[0] + ".svg"
            for (let i = 0; i < icons.length; i++) {
                const p = Quickshell.iconPath(icons[i], true)
                if (p !== "") return p
            }
            return ""
        }
        readonly property int hue: {
            let h = 7
            for (let i = 0; i < label.length; i++) h = (h * 31 + label.charCodeAt(i)) % 360
            return h
        }
        Image {
            id: img
            anchors.fill: parent
            source: ai.src
            sourceSize: Qt.size(ai.size * 2, ai.size * 2)
            smooth: true; mipmap: true
            visible: status === Image.Ready
            onStatusChanged: if (status === Image.Error && !ai.triedBundled) ai.triedBundled = true
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: ai.size * 0.06
            visible: !img.visible
            radius: width * 0.235
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.hsla(ai.hue / 360, 0.75, 0.64, 1) }
                GradientStop { position: 1; color: Qt.hsla(ai.hue / 360, 0.8, 0.42, 1) }
            }
            Rectangle {   // блик сверху
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height / 2; radius: parent.radius
                color: "#26ffffff"
            }
            Text {
                anchors.centerIn: parent
                text: ai.label.charAt(0)
                color: "white"
                font.family: "Inter"; font.pixelSize: ai.size * 0.44; font.weight: Font.Bold
            }
        }
    }

    // SVG-значок
    component Svg: Image {
        property string name: ""
        property int px: 18
        source: "file:///usr/share/ssabitov/icons/" + name + ".svg"
        sourceSize: Qt.size(px * 2, px * 2)
        width: px; height: px
        smooth: true
    }

    // Кнопка в панели с подсветкой
    component BarButton: Item {
        id: bb
        property string icon: ""
        property real iconOpacity: 1
        signal clicked()
        width: 30; height: 24
        Rectangle {
            anchors.fill: parent; radius: 6
            color: "#ffffff"
            opacity: bbm.pressed ? 0.28 : (bbm.containsMouse ? 0.16 : 0)
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        Image {
            anchors.centerIn: parent
            source: "file:///usr/share/ssabitov/icons/" + bb.icon + ".svg"
            sourceSize: Qt.size(36, 36)
            width: 18; height: 18
            opacity: bb.iconOpacity
            scale: bbm.pressed ? 0.85 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        MouseArea { id: bbm; anchors.fill: parent; hoverEnabled: true; onClicked: bb.clicked() }
    }

    // Ползунок
    component SSlider: Item {
        id: sl
        property int value: 50
        property string icon: ""
        signal moved(int v)
        signal released(int v)
        height: 30
        Rectangle {
            id: track
            anchors.fill: parent; radius: 15
            color: "#38ffffff"
            Rectangle {
                width: Math.max(height, track.width * sl.value / 100)
                height: parent.height; radius: 15
                color: "#ffffff"
                Behavior on width { enabled: !slm.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
            Image {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                source: "file:///usr/share/ssabitov/icons/" + sl.icon + ".svg"
                sourceSize: Qt.size(32, 32); width: 16; height: 16
            }
        }
        MouseArea {
            id: slm
            anchors.fill: parent
            function upd(mx) { sl.value = Math.max(0, Math.min(100, Math.round(mx / width * 100))); sl.moved(sl.value) }
            onPressed: m => upd(m.x)
            onPositionChanged: m => { if (pressed) upd(m.x) }
            onReleased: sl.released(sl.value)
        }
    }

    // Плитка-переключатель
    component Tile: Rectangle {
        id: tl
        property string icon: ""
        property string title: ""
        property string sub: ""
        property bool active: false
        signal toggled()
        height: 60; radius: 16
        color: tlm.containsMouse ? "#2effffff" : "#1fffffff"
        Behavior on color { ColorAnimation { duration: 150 } }
        scale: tlm.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
        Rectangle {
            id: dot
            x: 10; anchors.verticalCenter: parent.verticalCenter
            width: 38; height: 38; radius: 19
            color: tl.active ? "#0a84ff" : "#45ffffff"
            Behavior on color { ColorAnimation { duration: 220 } }
            Image {
                anchors.centerIn: parent
                source: "file:///usr/share/ssabitov/icons/" + tl.icon + ".svg"
                sourceSize: Qt.size(40, 40); width: 19; height: 19
            }
        }
        Column {
            anchors.left: dot.right; anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            Text { text: tl.title; color: "#ffffff"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
            Text { text: tl.sub; color: "#b8bfcf"; font.family: "Inter"; font.pixelSize: 11 }
        }
        MouseArea { id: tlm; anchors.fill: parent; hoverEnabled: true; onClicked: tl.toggled() }
    }

    // Пункт меню
    component MenuRow: Rectangle {
        id: mr
        property string text: ""
        property string hint: ""
        signal clicked()
        width: parent ? parent.width : 240
        height: 28; radius: 6
        color: mrm.containsMouse ? "#0a84ff" : "transparent"
        Text {
            anchors.left: parent.left; anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: mr.text; color: "#ffffff"; font.family: "Inter"; font.pixelSize: 13
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: mr.hint; color: mrm.containsMouse ? "#e6efff" : "#8a91a5"
            font.family: "Inter"; font.pixelSize: 12
        }
        MouseArea { id: mrm; anchors.fill: parent; hoverEnabled: true; onClicked: mr.clicked() }
    }

    // =================================================================
    //  ОБОИ — с плавной сменой
    // =================================================================
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: wallWin
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "ssabitov-wallpaper"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"

            Item {
                anchors.fill: parent
                opacity: root.bootT
                scale: 1.06 - 0.06 * root.bootT        // лёгкий «наезд» при входе

                Image {
                    id: wa
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; cache: false; smooth: true
                    Component.onCompleted: source = "file://" + root.wallpaper
                    onStatusChanged: if (status === Image.Error && root.wallpaper !== root.fallbackWall) root.wallpaper = root.fallbackWall
                }
                Image {
                    id: wb
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; cache: false; smooth: true
                    opacity: 0
                    onStatusChanged: if (status === Image.Ready && source !== wa.source) fade.restart()
                }
                SequentialAnimation {
                    id: fade
                    NumberAnimation { target: wb; property: "opacity"; from: 0; to: 1; duration: 700; easing.type: Easing.InOutQuad }
                    ScriptAction { script: { wa.source = wb.source; wb.opacity = 0 } }
                }
                Connections {
                    target: root
                    function onWallpaperChanged() { wb.source = "file://" + root.wallpaper }
                }
            }
        }
    }

    // =================================================================
    //  ВЕРХНЯЯ ПАНЕЛЬ
    // =================================================================
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "ssabitov-bar"
            WlrLayershell.layer: root.overlayVisible ? WlrLayer.Overlay : WlrLayer.Top
            anchors { top: true; left: true; right: true }
            implicitHeight: 32
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: "#66000000"
                opacity: root.bootT
            }

            Item {
                anchors.fill: parent
                opacity: root.bootT
                transform: Translate { y: -12 * (1 - root.bootT) }

                // ---- слева: логотип + монитор системы ----
                Row {
                    anchors.left: parent.left; anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Item {
                        width: 30; height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            anchors.fill: parent; radius: 6; color: "#ffffff"
                            opacity: root.menuOpen ? 0.2 : (logoMa.containsMouse ? 0.14 : 0)
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }
                        Image {
                            id: logoImg
                            anchors.centerIn: parent
                            source: root.assets + "logo-mark.svg"
                            sourceSize: Qt.size(56, 42)
                            width: 26; height: 19
                            rotation: logoMa.containsMouse ? 360 : 0
                            Behavior on rotation { NumberAnimation { duration: 700; easing.type: Easing.OutBack } }
                        }
                        MouseArea { id: logoMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.open("menuOpen") }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        Repeater {
                            model: [
                                "CPU  " + root.cpu + "%",
                                "RAM  " + root.ram + "%",
                                "SSD  " + root.ssd + "%",
                                root.speed(root.tx) + " / " + root.speed(root.rx)
                            ]
                            Row {
                                required property var modelData
                                required property int index
                                spacing: 12
                                Text {
                                    visible: index > 0
                                    text: "|"; color: "#80ffffff"
                                    font.family: root.uiFont; font.pixelSize: 14
                                }
                                Text {
                                    text: modelData; color: root.fg
                                    font.family: root.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                                }
                            }
                        }
                        // мини-график загрузки процессора
                        Canvas {
                            id: spark
                            width: 34; height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            property var points: root.cpuHistory
                            onPointsChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.reset()
                                c.strokeStyle = "rgba(255,255,255,0.85)"
                                c.lineWidth = 1.3
                                c.beginPath()
                                for (let i = 0; i < points.length; i++) {
                                    const x = i * width / (points.length - 1)
                                    const y = height - 1 - (points[i] / 100) * (height - 2)
                                    if (i === 0) c.moveTo(x, y); else c.lineTo(x, y)
                                }
                                c.stroke()
                            }
                        }
                    }
                }

                // ---- центр: дата и время (Алматы) ----
                Row {
                    anchors.centerIn: parent
                    spacing: 18
                    Text {
                        text: clock.date.toLocaleString(Qt.locale("ru_RU"), "d MMMM")
                        color: root.fg
                        font.family: root.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                    }
                    Text {
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        color: root.fg
                        font.family: root.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                        // мигающее двоеточие не делаем: как в macOS, ровно
                    }
                }

                // ---- справа: значки ----
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    BarButton { icon: "camera"; onClicked: root.toast("Камера сейчас не используется") }

                    // оранжевая «капсула» записи экрана
                    Item {
                        width: 52; height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            id: pill
                            anchors.centerIn: parent
                            width: 46; height: 20; radius: 10
                            color: root.recording ? "#ff3b30" : root.accent
                            Behavior on color { ColorAnimation { duration: 250 } }
                            scale: pillMa.pressed ? 0.9 : (pillMa.containsMouse ? 1.06 : 1)
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                            Row {
                                anchors.centerIn: parent; spacing: 3
                                Rectangle { width: 7; height: 2; radius: 1; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    width: 10; height: 10; radius: 5
                                    color: "transparent"; border.color: "white"; border.width: 2
                                    SequentialAnimation on opacity {
                                        running: root.recording; loops: Animation.Infinite
                                        NumberAnimation { to: 0.3; duration: 600 }
                                        NumberAnimation { to: 1; duration: 600 }
                                    }
                                }
                                Rectangle { width: 7; height: 2; radius: 1; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                        MouseArea {
                            id: pillMa; anchors.fill: parent; hoverEnabled: true
                            onClicked: { root.recording = !root.recording; root.toast(root.recording ? "Запись экрана включена (демо)" : "Запись остановлена") }
                        }
                    }

                    BarButton { icon: root.wifiOn ? "wifi" : "wifi-off"; onClicked: root.open("ccOpen") }
                    BarButton { icon: "bluetooth"; iconOpacity: root.btOn ? 1 : 0.45; onClicked: root.open("ccOpen") }
                    BarButton {
                        icon: "moon"; iconOpacity: root.dnd ? 1 : 0.9
                        onClicked: { root.dnd = !root.dnd; root.toast(root.dnd ? "Не беспокоить: вкл" : "Не беспокоить: выкл") }
                    }
                    BarButton { icon: root.volume === 0 ? "volume-off" : "volume"; onClicked: root.open("ccOpen") }
                    BarButton { icon: "power"; onClicked: root.open("powerOpen") }
                }
            }
        }
    }

    // =================================================================
    //  ДОК
    // =================================================================
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "ssabitov-dock"
            WlrLayershell.layer: root.overlayVisible ? WlrLayer.Overlay : WlrLayer.Top
            anchors { bottom: true }
            implicitWidth: dockBg.width + 60
            implicitHeight: 140
            exclusiveZone: 84
            color: "transparent"
            mask: Region { item: dockBg }

            Rectangle {
                id: dockBg
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10 - 90 * (1 - root.bootT)     // выезжает снизу при входе
                height: 70
                width: dockRow.width + 26
                radius: 24
                color: "#8c16171d"
                border.color: "#38ffffff"; border.width: 1
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }

            Row {
                id: dockRow
                anchors.horizontalCenter: dockBg.horizontalCenter
                anchors.bottom: dockBg.bottom; anchors.bottomMargin: 10
                spacing: 10
                HoverHandler { id: dockHover }

                Repeater {
                    model: [{ name: "Launchpad", kind: "launcher" }]
                           .concat(root.dockApps)
                           .concat([{ kind: "sep" }, { name: "Корзина", icons: ["user-trash"], kind: "trash" }])

                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool sep: modelData.kind === "sep"
                        property bool running: false
                        property real bounce: 0
                        width: sep ? 1 : 50; height: 50

                        // увеличение под курсором, как в macOS
                        readonly property real dist: Math.abs(dockHover.point.position.x - (x + width / 2))
                        readonly property real zoomTarget: (!sep && dockHover.hovered) ? 1 + 0.55 * Math.max(0, 1 - dist / 120) : 1
                        property real zoom: zoomTarget
                        Behavior on zoom { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.002 } }
                        z: zoom

                        // появление по очереди при входе
                        opacity: root.clamp01(root.bootT * 2.2 - index * 0.08)

                        Rectangle {
                            visible: cell.sep
                            width: 1; height: 42; anchors.centerIn: parent
                            color: "#45ffffff"
                        }

                        Item {
                            visible: !cell.sep
                            anchors.fill: parent
                            transformOrigin: Item.Bottom
                            scale: cell.zoom
                            transform: Translate { y: cell.bounce }

                            // кнопка Launchpad
                            Rectangle {
                                visible: cell.modelData.kind === "launcher"
                                anchors.fill: parent; anchors.margins: 3
                                radius: 11
                                color: "#26ffffff"
                                Grid {
                                    anchors.centerIn: parent
                                    columns: 3; spacing: 4
                                    Repeater {
                                        model: 9
                                        Rectangle {
                                            required property int index
                                            width: 9; height: 9; radius: 2.5
                                            color: ["#ff9f0a", "#a4d86e", "#ff6b5e", "#8e7dff", "#7fa8ff", "#ff8a3d", "#c77dff", "#3ccf91", "#37b7c9"][index]
                                        }
                                    }
                                }
                            }
                            AppIcon {
                                visible: cell.modelData.kind !== "launcher"
                                anchors.fill: parent
                                size: 50
                                icons: cell.modelData.icons || []
                                label: cell.modelData.name || "?"
                            }
                        }

                        // точка «запущено»
                        Rectangle {
                            visible: !cell.sep
                            width: 4; height: 4; radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.bottom; anchors.topMargin: 3
                            color: "#e6ffffff"
                            opacity: cell.running ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 300 } }
                        }

                        // подпись при наведении
                        Rectangle {
                            id: tipBox
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: -58 - 6 * tipT
                            property real tipT: (!cell.sep && cellMa.containsMouse) ? 1 : 0
                            Behavior on tipT { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            visible: tipT > 0.01
                            opacity: tipT
                            width: tip.width + 20; height: 26; radius: 7
                            color: "#e61c1e26"
                            border.color: "#26ffffff"
                            Text { id: tip; anchors.centerIn: parent; text: cell.modelData.name || ""; color: "#ffffff"; font.family: "Inter"; font.pixelSize: 12 }
                        }

                        // «подпрыгивание» при запуске
                        SequentialAnimation {
                            id: bounceAnim
                            loops: 2
                            NumberAnimation { target: cell; property: "bounce"; to: -24; duration: 220; easing.type: Easing.OutQuad }
                            NumberAnimation { target: cell; property: "bounce"; to: 0; duration: 380; easing.type: Easing.OutBounce }
                        }

                        MouseArea {
                            id: cellMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !cell.sep
                            onClicked: {
                                const k = cell.modelData.kind
                                if (k === "launcher") { root.open("launcherOpen"); return }
                                if (k === "trash") { root.toast("Корзина пуста"); return }
                                bounceAnim.restart()
                                cell.running = true
                                root.launch(cell.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    //  ВСПЛЫВАЮЩИЕ ОКНА
    // =================================================================
    PanelWindow {
        id: overlay
        screen: Quickshell.screens[0]
        visible: root.overlayVisible
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "ssabitov-overlay"
        WlrLayershell.keyboardFocus: root.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        MouseArea { anchors.fill: parent; onClicked: root.closeAll() }
        Item { anchors.fill: parent; focus: !root.launcherOpen; Keys.onEscapePressed: root.closeAll() }

        // ================= LAUNCHPAD =================
        Item {
            id: launcher
            anchors.fill: parent
            visible: root.launcherT > 0.002
            opacity: root.launcherT

            property string query: ""
            property int page: 0
            property real stag: 0
            readonly property int perPage: 24
            readonly property var filtered: root.apps.filter(a => (root.isLive || a.name !== "Установка") && a.name.toLowerCase().indexOf(query.toLowerCase()) !== -1)
            readonly property int pages: Math.max(1, Math.ceil(filtered.length / perPage))

            NumberAnimation { id: stagAnim; target: launcher; property: "stag"; from: 0; to: 2; duration: 900; easing.type: Easing.OutCubic }
            Connections {
                target: root
                function onLauncherOpenChanged() {
                    if (root.launcherOpen) { search.text = ""; launcher.page = 0; stagAnim.restart(); search.forceActiveFocus() }
                }
            }
            onQueryChanged: { page = 0; stagAnim.restart() }

            // размытые обои: маленькая копия, растянутая на экран
            Image {
                anchors.fill: parent
                source: "file://" + root.wallpaper
                sourceSize: Qt.size(96, 54)
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
            Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.28 }

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeAll()
                onWheel: w => {
                    if (w.angleDelta.y < 0 || w.angleDelta.x < 0) launcher.page = Math.min(launcher.pages - 1, launcher.page + 1)
                    else launcher.page = Math.max(0, launcher.page - 1)
                }
            }

            // всё содержимое «наезжает» при открытии
            Item {
                id: lpContent
                anchors.fill: parent
                scale: 1.12 - 0.12 * root.launcherT

                // ---- поиск ----
                Rectangle {
                    id: searchBox
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 52
                    width: search.activeFocus ? 470 : 430
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    height: 40; radius: 20
                    color: "#40000000"
                    border.color: search.activeFocus ? "#99ffffff" : "#59ffffff"; border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                    Image {
                        x: 16; anchors.verticalCenter: parent.verticalCenter
                        source: root.assets + "icons/search.svg"
                        sourceSize: Qt.size(36, 36); width: 17; height: 17; opacity: 0.85
                    }
                    TextInput {
                        id: search
                        x: 46; width: parent.width - 62
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.fg
                        font.family: root.uiFont; font.pixelSize: 15
                        selectionColor: root.blue
                        clip: true
                        onTextChanged: launcher.query = text
                        Keys.onEscapePressed: root.closeAll()
                        Keys.onReturnPressed: if (launcher.filtered.length > 0) root.launch(launcher.filtered[0])
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_PageDown) launcher.page = Math.min(launcher.pages - 1, launcher.page + 1)
                            if (e.key === Qt.Key_PageUp) launcher.page = Math.max(0, launcher.page - 1)
                        }
                    }
                    Text {
                        x: 46; anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: "Search applications"; color: "#ccffffff"
                        font.family: root.uiFont; font.pixelSize: 15
                    }
                }

                // ---- страницы с иконками (листаются со скольжением) ----
                Item {
                    id: pagesView
                    anchors.top: searchBox.bottom; anchors.topMargin: 40
                    anchors.left: parent.left; anchors.right: parent.right
                    height: 4 * 158
                    clip: true

                    Row {
                        x: -launcher.page * pagesView.width
                        Behavior on x { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

                        Repeater {
                            model: root.launcherT > 0 ? launcher.pages : 0
                            Item {
                                id: pageItem
                                required property int index
                                width: pagesView.width; height: pagesView.height

                                Grid {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    columns: 6
                                    columnSpacing: 58
                                    rowSpacing: 22

                                    Repeater {
                                        model: launcher.filtered.slice(pageItem.index * launcher.perPage, (pageItem.index + 1) * launcher.perPage)
                                        Item {
                                            id: appCell
                                            required property var modelData
                                            required property int index
                                            width: 128; height: 136
                                            // каскадное появление с «пружиной»
                                            readonly property real p: root.clamp01(launcher.stag * 1.6 - index * 0.045)
                                            opacity: p
                                            scale: 0.4 + 0.6 * root.backOut(p)

                                            AppIcon {
                                                id: bigIcon
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                size: 104
                                                icons: appCell.modelData.icons
                                                logo: appCell.modelData.logo === true
                                                label: appCell.modelData.name
                                                scale: appMa.pressed ? 0.88 : (appMa.containsMouse ? 1.08 : 1)
                                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.top: bigIcon.bottom; anchors.topMargin: 6
                                                text: appCell.modelData.name
                                                color: root.fg
                                                font.family: root.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                                                style: Text.Raised; styleColor: "#73000000"
                                            }
                                            MouseArea { id: appMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.launch(appCell.modelData) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: launcher.filtered.length === 0
                    text: "Ничего не найдено"
                    color: root.dim; font.family: root.uiFont; font.pixelSize: 18
                }

                // ---- точки страниц ----
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: pagesView.bottom; anchors.topMargin: 8
                    spacing: 12
                    visible: launcher.pages > 1
                    Repeater {
                        model: launcher.pages
                        Rectangle {
                            required property int index
                            width: index === launcher.page ? 20 : 8; height: 8; radius: 4
                            color: index === launcher.page ? "#ffffff" : "#73ffffff"
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: launcher.page = index }
                        }
                    }
                }
            }
        }

        // ================= ПУНКТ УПРАВЛЕНИЯ =================
        Rectangle {
            id: ccBox
            visible: root.ccT > 0.002
            opacity: root.ccT
            scale: 0.92 + 0.08 * root.backOut(root.ccT)
            transformOrigin: Item.TopRight
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 40 - 10 * (1 - root.ccT)
            width: 360
            height: (root.ccPage === "main" ? ccCol.height : 470) + 28
            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            radius: 22
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            clip: true
            MouseArea { anchors.fill: parent }

            // ----- главная страница -----
            Column {
                id: ccCol
                x: 14 - (root.ccPage === "main" ? 0 : 60)
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                opacity: root.ccPage === "main" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                visible: opacity > 0.01
                y: 14
                width: parent.width - 28
                spacing: 10

                Grid {
                    columns: 2; spacing: 10; width: parent.width
                    Tile {
                        width: (ccCol.width - 10) / 2
                        icon: root.wifiOn ? "wifi" : "wifi-off"; title: "Wi-Fi"
                        sub: root.ethConnected ? "Кабель" : (root.wifiConnected !== "" ? root.wifiConnected : (root.wifiOn ? "Вкл." : "Выкл."))
                        active: root.wifiOn
                        onToggled: root.openPage("wifi")
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        icon: "bluetooth"; title: "Bluetooth"
                        sub: root.btOn ? "Вкл." : "Выкл."; active: root.btOn
                        onToggled: root.openPage("bt")
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        icon: "moon"; title: "Не беспокоить"
                        sub: root.dnd ? "Вкл." : "Выкл."; active: root.dnd
                        onToggled: root.dnd = !root.dnd
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        icon: "volume"; title: "Звук"
                        sub: "Устройства"; active: !root.muted
                        onToggled: root.openPage("sound")
                    }
                }

                Text { text: "Звук"; color: root.dim; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                SSlider {
                    width: parent.width; icon: "speaker-dark"; value: root.volume
                    onMoved: v => root.volume = v
                    onReleased: v => root.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v + "%"])
                }
                Text { text: "Яркость"; color: root.dim; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                SSlider {
                    width: parent.width; icon: "sun"; value: root.brightness
                    onMoved: v => root.brightness = v
                    onReleased: v => root.run(["brightnessctl", "set", v + "%"])
                }

                // обновления
                Rectangle {
                    width: parent.width; height: 52; radius: 14
                    color: "#1fffffff"
                    Column {
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Обновления"; color: root.fg; font.family: root.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text {
                            color: root.dim; font.family: root.uiFont; font.pixelSize: 11
                            text: root.isLive ? "Сначала установите систему"
                                : root.updatesChecking ? "Проверяю…"
                                : root.updatesCount < 0 ? "Нажмите «Проверить»"
                                : root.updatesCount === 0 ? "Система обновлена" : "Доступно: " + root.updatesCount
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        width: updLbl.width + 24; height: 30; radius: 9
                        color: root.updatesCount > 0 ? root.blue : (updMa.containsMouse ? "#38ffffff" : "#26ffffff")
                        Text { id: updLbl; anchors.centerIn: parent; color: "white"; font.family: root.uiFont; font.pixelSize: 12
                               text: root.updatesCount > 0 ? "Обновить" : "Проверить" }
                        MouseArea {
                            id: updMa; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (root.updatesCount > 0 || root.isLive) { root.closeAll(); root.run(["ssabitov-term", "ssabitov-update"]) }
                                else { root.updatesChecking = true; updCheck.running = true }
                            }
                        }
                    }
                }

                Row {
                    spacing: 10
                    Repeater {
                        model: [
                            { t: "О системе", a: "about" },
                            { t: "Обои",      a: "wall" },
                            { t: "Питание",   a: "power" }
                        ]
                        Rectangle {
                            required property var modelData
                            width: (ccCol.width - 20) / 3; height: 40; radius: 12
                            color: btnMa.containsMouse ? "#2effffff" : "#1fffffff"
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: modelData.t; color: root.fg; font.family: root.uiFont; font.pixelSize: 12 }
                            MouseArea {
                                id: btnMa; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    if (modelData.a === "about") root.open("aboutOpen")
                                    else if (modelData.a === "wall") root.open("wallOpen")
                                    else root.open("powerOpen")
                                }
                            }
                        }
                    }
                }
            }

            // ----- вложенные страницы -----
            Item {
                id: subPage
                x: (root.ccPage === "main" ? 60 : 0) + 14
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                opacity: root.ccPage === "main" ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 200 } }
                visible: opacity > 0.01
                y: 14
                width: parent.width - 28; height: 470

                // заголовок с кнопкой «назад»
                Row {
                    id: subHead
                    spacing: 10
                    Rectangle {
                        width: 30; height: 30; radius: 15
                        color: backMa.containsMouse ? "#38ffffff" : "#1fffffff"
                        Text { anchors.centerIn: parent; text: "‹"; color: "white"; font.pixelSize: 22; anchors.verticalCenterOffset: -2 }
                        MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.ccPage = "main" }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.ccPage === "wifi" ? "Wi-Fi" : root.ccPage === "bt" ? "Bluetooth" : "Звук"
                        color: root.fg; font.family: root.uiFont; font.pixelSize: 17; font.weight: Font.Bold
                    }
                }
                // переключатель / действие справа
                Rectangle {
                    anchors.right: parent.right; y: 3
                    visible: root.ccPage !== "sound"
                    width: 46; height: 26; radius: 13
                    readonly property bool on: root.ccPage === "wifi" ? root.wifiOn : root.btOn
                    color: on ? "#34c759" : "#55ffffff"
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Rectangle {
                        width: 22; height: 22; radius: 11; y: 2; color: "white"
                        x: parent.on ? parent.width - width - 2 : 2
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.ccPage === "wifi") {
                                root.wifiOn = !root.wifiOn
                                root.run(["nmcli", "radio", "wifi", root.wifiOn ? "on" : "off"])
                            } else {
                                root.btOn = !root.btOn
                                root.run(["bluetoothctl", "power", root.btOn ? "on" : "off"])
                            }
                        }
                    }
                }

                // ===== Wi-Fi =====
                Column {
                    visible: root.ccPage === "wifi"
                    anchors.top: subHead.bottom; anchors.topMargin: 14
                    width: parent.width; spacing: 6

                    Text {
                        visible: root.ethConnected
                        text: "Подключено по кабелю"; color: root.dim; font.family: root.uiFont; font.pixelSize: 12
                    }
                    Text {
                        visible: !root.wifiDevice
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Wi-Fi адаптер не найден. В виртуальной машине интернет идёт через кабель — это нормально."
                        color: root.dim; font.family: root.uiFont; font.pixelSize: 12
                    }
                    Flickable {
                        width: parent.width; height: 340
                        contentHeight: wifiCol.height; clip: true
                        Column {
                            id: wifiCol
                            width: parent.width; spacing: 4
                            Repeater {
                                model: root.ccPage === "wifi" ? root.wifiList : []
                                Rectangle {
                                    id: net
                                    required property var modelData
                                    readonly property bool asking: root.wifiAsk === modelData.ssid
                                    width: wifiCol.width
                                    height: asking ? 92 : 42; radius: 10
                                    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    color: netMa.containsMouse || asking ? "#26ffffff" : "transparent"
                                    clip: true
                                    // сила сигнала: 4 столбика
                                    Row {
                                        x: 12; y: 13; spacing: 2
                                        Repeater {
                                            model: 4
                                            Rectangle {
                                                required property int index
                                                width: 3; height: 4 + index * 3; radius: 1
                                                anchors.bottom: parent.bottom
                                                color: net.modelData.signal > index * 25 ? "white" : "#55ffffff"
                                            }
                                        }
                                    }
                                    Text {
                                        x: 40; y: 12; width: parent.width - 90; elide: Text.ElideRight
                                        text: net.modelData.ssid; color: root.fg
                                        font.family: root.uiFont; font.pixelSize: 13; font.weight: net.modelData.active ? Font.DemiBold : Font.Normal
                                    }
                                    Text {
                                        anchors.right: parent.right; anchors.rightMargin: 12; y: 12
                                        text: net.modelData.active ? "✓" : (net.modelData.secure ? "🔒" : "")
                                        color: net.modelData.active ? "#34c759" : root.dim; font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: netMa; width: parent.width; height: 42; hoverEnabled: true
                                        onClicked: {
                                            if (net.modelData.active) return
                                            if (net.modelData.secure) root.wifiAsk = net.asking ? "" : net.modelData.ssid
                                            else root.connectWifi(net.modelData.ssid, false, "")
                                        }
                                    }
                                    // ввод пароля
                                    Row {
                                        visible: net.asking
                                        x: 12; y: 48; spacing: 8
                                        Rectangle {
                                            width: net.width - 120; height: 34; radius: 9
                                            color: "#40000000"; border.color: "#66ffffff"
                                            TextInput {
                                                id: wpw
                                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                                verticalAlignment: TextInput.AlignVCenter
                                                echoMode: TextInput.Password; color: "white"
                                                font.family: root.uiFont; font.pixelSize: 13; clip: true
                                                onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                                                Keys.onReturnPressed: root.connectWifi(net.modelData.ssid, true, text)
                                            }
                                            Text {
                                                anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                                visible: wpw.text === ""; text: "Пароль сети"; color: "#88ffffff"
                                                font.family: root.uiFont; font.pixelSize: 13
                                            }
                                        }
                                        Rectangle {
                                            width: 84; height: 34; radius: 9; color: root.blue
                                            opacity: root.wifiBusy ? 0.6 : 1
                                            Text { anchors.centerIn: parent; color: "white"; font.family: root.uiFont; font.pixelSize: 12
                                                   text: root.wifiBusy ? "…" : "Войти" }
                                            MouseArea { anchors.fill: parent; enabled: !root.wifiBusy; onClicked: root.connectWifi(net.modelData.ssid, true, wpw.text) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 34; radius: 10
                        color: rsMa.containsMouse ? "#38ffffff" : "#1fffffff"
                        Text { anchors.centerIn: parent; text: wifiScan.running ? "Поиск сетей…" : "Обновить список"; color: "white"; font.family: root.uiFont; font.pixelSize: 12 }
                        MouseArea { id: rsMa; anchors.fill: parent; hoverEnabled: true; onClicked: { wifiScan.acc = []; wifiScan.running = true } }
                    }
                }

                // ===== Звук =====
                Column {
                    visible: root.ccPage === "sound"
                    anchors.top: subHead.bottom; anchors.topMargin: 14
                    width: parent.width; spacing: 8

                    Row {
                        spacing: 10; width: parent.width
                        SSlider {
                            width: parent.width - 52; icon: "speaker-dark"; value: root.volume
                            onMoved: v => root.volume = v
                            onReleased: v => root.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v + "%"])
                        }
                        Rectangle {
                            width: 42; height: 30; radius: 15
                            color: root.muted ? "#ff453a" : "#26ffffff"
                            Image { anchors.centerIn: parent; source: root.assets + "icons/" + (root.muted ? "volume-off" : "volume") + ".svg"; sourceSize: Qt.size(36, 36); width: 17; height: 17 }
                            MouseArea { anchors.fill: parent; onClicked: { root.muted = !root.muted; root.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", root.muted ? "1" : "0"]) } }
                        }
                    }
                    Text { text: "Вывод звука"; color: root.dim; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text {
                        visible: root.sinks.length === 0
                        text: "Устройства не найдены"; color: root.dim; font.family: root.uiFont; font.pixelSize: 12
                    }
                    Repeater {
                        model: root.ccPage === "sound" ? root.sinks : []
                        Rectangle {
                            required property var modelData
                            readonly property bool cur: modelData.name === root.defaultSink
                            width: parent.width; height: 42; radius: 10
                            color: snMa.containsMouse ? "#26ffffff" : "transparent"
                            Rectangle {
                                x: 12; anchors.verticalCenter: parent.verticalCenter
                                width: 18; height: 18; radius: 9
                                color: parent.cur ? root.blue : "transparent"; border.color: parent.cur ? root.blue : "#88ffffff"; border.width: 2
                                Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "white"; visible: parent.parent.cur }
                            }
                            Text {
                                x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54; elide: Text.ElideRight
                                text: modelData.desc; color: root.fg; font.family: root.uiFont; font.pixelSize: 13
                            }
                            MouseArea {
                                id: snMa; anchors.fill: parent; hoverEnabled: true
                                onClicked: { root.defaultSink = modelData.name; root.run(["pactl", "set-default-sink", modelData.name]) }
                            }
                        }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Bluetooth-наушники появятся здесь после подключения на странице Bluetooth."
                        color: "#88ffffff"; font.family: root.uiFont; font.pixelSize: 11
                    }
                }

                // ===== Bluetooth =====
                Column {
                    visible: root.ccPage === "bt"
                    anchors.top: subHead.bottom; anchors.topMargin: 14
                    width: parent.width; spacing: 6

                    Text {
                        visible: root.btDevices.length === 0
                        width: parent.width; wrapMode: Text.WordWrap
                        text: root.btOn ? "Включите на наушниках режим сопряжения и нажмите «Найти устройства»."
                                        : "Bluetooth выключен или адаптер не найден."
                        color: root.dim; font.family: root.uiFont; font.pixelSize: 12
                    }
                    Flickable {
                        width: parent.width; height: 330
                        contentHeight: btCol.height; clip: true
                        Column {
                            id: btCol
                            width: parent.width; spacing: 4
                            Repeater {
                                model: root.ccPage === "bt" ? root.btDevices : []
                                Rectangle {
                                    id: dev
                                    required property var modelData
                                    width: btCol.width; height: 46; radius: 10
                                    color: dvMa.containsMouse ? "#26ffffff" : "transparent"
                                    Rectangle {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter
                                        width: 30; height: 30; radius: 15
                                        color: dev.modelData.connected ? root.blue : "#33ffffff"
                                        Image { anchors.centerIn: parent; source: root.assets + "icons/bluetooth.svg"; sourceSize: Qt.size(32, 32); width: 15; height: 15 }
                                    }
                                    Column {
                                        x: 50; anchors.verticalCenter: parent.verticalCenter
                                        Text { text: dev.modelData.name; color: root.fg; font.family: root.uiFont; font.pixelSize: 13; width: btCol.width - 70; elide: Text.ElideRight }
                                        Text { text: dev.modelData.connected ? "Подключено" : "Нажмите, чтобы подключить"; color: root.dim; font.family: root.uiFont; font.pixelSize: 11 }
                                    }
                                    MouseArea {
                                        id: dvMa; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            btAct.label = dev.modelData.connected ? "Отключено: " + dev.modelData.name : "Подключено: " + dev.modelData.name
                                            btAct.command = ["ssabitov-bt", dev.modelData.connected ? "disconnect" : "connect", dev.modelData.mac]
                                            btAct.running = true
                                            root.toast((dev.modelData.connected ? "Отключаю " : "Подключаю ") + dev.modelData.name + "…")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 34; radius: 10
                        color: root.btScanning ? root.blue : (scMa.containsMouse ? "#38ffffff" : "#1fffffff")
                        Text { anchors.centerIn: parent; text: root.btScanning ? "Поиск устройств… (10 сек)" : "Найти устройства"; color: "white"; font.family: root.uiFont; font.pixelSize: 12 }
                        MouseArea {
                            id: scMa; anchors.fill: parent; hoverEnabled: true; enabled: !root.btScanning && root.btOn
                            onClicked: { root.btScanning = true; btScan.running = true }
                        }
                    }
                }
            }
        }

        // ================= МЕНЮ ЛОГОТИПА =================
        Rectangle {
            visible: root.menuT > 0.002
            opacity: root.menuT
            scale: 0.94 + 0.06 * root.menuT
            transformOrigin: Item.TopLeft
            x: 8; y: 36 - 8 * (1 - root.menuT)
            width: 260; height: menuCol.height + 12; radius: 12
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            MouseArea { anchors.fill: parent }
            Column {
                id: menuCol
                x: 6; y: 6; width: parent.width - 12
                MenuRow { text: "Об этой системе"; onClicked: root.open("aboutOpen") }
                MenuRow {
                    visible: root.isLive
                    text: "Установить Ssabitov на диск…"
                    onClicked: { root.closeAll(); root.run(["ssabitov-term", "sudo", "ssabitov-install"]) }
                }
                MenuRow { text: "Заблокировать экран"; hint: "Super L"; onClicked: { root.closeAll(); lockScreen.lock() } }
                Rectangle { width: parent.width; height: 1; color: "#26ffffff" }
                MenuRow { text: "Приложения"; hint: "Super D"; onClicked: root.open("launcherOpen") }
                MenuRow { text: "Обои…"; hint: "Super W"; onClicked: root.open("wallOpen") }
                MenuRow { text: "Пункт управления"; hint: "Super C"; onClicked: root.open("ccOpen") }
                MenuRow { text: "Терминал"; hint: "Super ↵"; onClicked: { root.closeAll(); root.run(["ssabitov-term"]) } }
                Rectangle { width: parent.width; height: 1; color: "#26ffffff" }
                MenuRow { text: "Перезагрузить…"; onClicked: root.run(["systemctl", "reboot"]) }
                MenuRow { text: "Выключить…"; onClicked: root.run(["systemctl", "poweroff"]) }
                MenuRow { text: "Выйти"; hint: "Super ⇧ E"; onClicked: root.run(root.isSway ? ["swaymsg", "exit"] : ["hyprctl", "dispatch", "exit"]) }
            }
        }

        // ================= ПИТАНИЕ =================
        Rectangle {
            visible: root.powerT > 0.002
            opacity: root.powerT
            scale: 0.94 + 0.06 * root.powerT
            transformOrigin: Item.TopRight
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 36 - 8 * (1 - root.powerT)
            width: 220; height: powCol.height + 12; radius: 12
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            MouseArea { anchors.fill: parent }
            Column {
                id: powCol
                x: 6; y: 6; width: parent.width - 12
                MenuRow { text: "Заблокировать"; hint: "Super L"; onClicked: { root.closeAll(); lockScreen.lock() } }
                MenuRow { text: "Выйти"; onClicked: root.run(root.isSway ? ["swaymsg", "exit"] : ["hyprctl", "dispatch", "exit"]) }
                MenuRow { text: "Перезагрузить"; onClicked: root.run(["systemctl", "reboot"]) }
                MenuRow { text: "Выключить"; onClicked: root.run(["systemctl", "poweroff"]) }
            }
        }

        // ================= ВЫБОР ОБОЕВ =================
        Rectangle {
            visible: root.wallT > 0.002
            opacity: root.wallT
            scale: 0.9 + 0.1 * root.backOut(root.wallT)
            anchors.centerIn: parent
            width: 800; height: 470; radius: 22
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            MouseArea { anchors.fill: parent }

            Text {
                x: 24; y: 20
                text: "Обои"; color: root.fg
                font.family: root.uiFont; font.pixelSize: 22; font.weight: Font.Bold
            }
            Text {
                x: 24; y: 50
                text: "Свои картинки клади в ~/Pictures/Wallpapers и жми «Обновить»"
                color: root.dim; font.family: root.uiFont; font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 20; y: 22
                spacing: 8
                Repeater {
                    model: [{ t: "Открыть папку", a: "open" }, { t: "Обновить", a: "refresh" }, { t: "Готово", a: "close" }]
                    Rectangle {
                        required property var modelData
                        width: bt.width + 24; height: 30; radius: 9
                        color: modelData.a === "close" ? root.blue : (wbm.containsMouse ? "#38ffffff" : "#1fffffff")
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text { id: bt; anchors.centerIn: parent; text: modelData.t; color: "white"; font.family: root.uiFont; font.pixelSize: 12 }
                        MouseArea {
                            id: wbm; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (modelData.a === "open") root.run(["thunar", root.home + "/Pictures/Wallpapers"])
                                else if (modelData.a === "refresh") root.refreshWallpapers()
                                else root.closeAll()
                            }
                        }
                    }
                }
            }

            Flickable {
                x: 20; y: 82
                width: parent.width - 40; height: parent.height - 102
                contentHeight: wallGrid.height
                clip: true
                Grid {
                    id: wallGrid
                    columns: 3; spacing: 16
                    Repeater {
                        model: root.wallT > 0 ? root.wallpapers : []
                        Item {
                            id: wcell
                            required property var modelData
                            required property int index
                            width: (800 - 40 - 32) / 3; height: width * 9 / 16
                            readonly property bool current: root.wallpaper === modelData
                            opacity: root.clamp01(root.wallT * 3 - index * 0.15)
                            scale: (wma.containsMouse ? 1.04 : 1)
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            Rectangle {
                                anchors.fill: parent; radius: 14
                                color: "transparent"
                                border.width: wcell.current ? 3 : 0
                                border.color: root.blue
                            }
                            Image {
                                anchors.fill: parent; anchors.margins: 5
                                source: "file://" + wcell.modelData
                                sourceSize: Qt.size(360, 202)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            MouseArea { id: wma; anchors.fill: parent; hoverEnabled: true; onClicked: root.setWallpaper(wcell.modelData) }
                        }
                    }
                }
            }
        }

        // ================= О СИСТЕМЕ =================
        Rectangle {
            visible: root.aboutT > 0.002
            opacity: root.aboutT
            scale: 0.9 + 0.1 * root.backOut(root.aboutT)
            anchors.centerIn: parent
            width: 390; height: 420; radius: 22
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            MouseArea { anchors.fill: parent }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 32; spacing: 8
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: root.assets + "logo-app.svg"
                    sourceSize: Qt.size(220, 220)
                    width: 110; height: 110
                    rotation: (1 - root.aboutT) * -25
                }
                Item { width: 1; height: 6 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ssabitov OS"; color: root.fg; font.family: root.uiFont; font.pixelSize: 26; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Версия 0.3 «Sunset»"; color: root.dim; font.family: root.uiFont; font.pixelSize: 13 }
                Item { width: 1; height: 10 }
                Repeater {
                    model: [
                        ["Ядро", root.about[0] || "…"],
                        ["Процессор", root.about[1] || "…"],
                        ["Память", root.about[2] || "…"],
                        ["Диск", root.about[3] || "…"],
                        ["Оболочка", root.isSway ? "Ssabitov Shell (Sway)" : "Ssabitov Shell (Hyprland)"]
                    ]
                    Row {
                        required property var modelData
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10
                        Text { width: 100; horizontalAlignment: Text.AlignRight; text: modelData[0]; color: root.dim; font.family: root.uiFont; font.pixelSize: 12 }
                        Text { width: 210; text: modelData[1]; color: root.fg; font.family: root.uiFont; font.pixelSize: 12; elide: Text.ElideRight }
                    }
                }
            }
        }
    }

    // =================================================================
    //  УВЕДОМЛЕНИЕ — выезжает справа
    // =================================================================
    PanelWindow {
        screen: Quickshell.screens[0]
        visible: root.toastT > 0.01 && !root.dnd
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ssabitov-toast"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; right: true }
        margins { top: 42; right: 0 }
        implicitWidth: toastBox.width + 24
        implicitHeight: 64
        color: "transparent"
        Rectangle {
            id: toastBox
            x: 12 + (1 - root.toastT) * (width + 30)
            width: Math.max(280, toastLbl.width + 76); height: 60; radius: 18
            color: root.panelBg
            border.color: "#2effffff"; border.width: 1
            Image {
                x: 12; anchors.verticalCenter: parent.verticalCenter
                source: root.assets + "logo-app.svg"
                sourceSize: Qt.size(72, 72); width: 36; height: 36
            }
            Column {
                x: 60; anchors.verticalCenter: parent.verticalCenter
                Text { text: "Ssabitov"; color: root.dim; font.family: root.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold }
                Text { id: toastLbl; text: root.toastText; color: root.fg; font.family: root.uiFont; font.pixelSize: 13 }
            }
        }
    }
}
