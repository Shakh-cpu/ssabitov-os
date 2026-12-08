// =====================================================================
//  Ssabitov Shell 0.2 "Sunset"
//  Верхняя панель, док, лаунчер, пункт управления, меню, выбор обоев
//  Quickshell / QML. Работает и в Hyprland, и в Sway.
// =====================================================================
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    // ---------- оформление ----------
    readonly property string uiFont: "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property color barBg: "#73000000"
    readonly property color panelBg: "#e6161821"
    readonly property color cardBg: "#1fffffff"
    readonly property color fg: "#f2f4ff"
    readonly property color dim: "#a8b0c8"
    readonly property color accent: "#ff6a1a"
    readonly property color blue: "#3d8bff"

    readonly property string home: Quickshell.env("HOME")
    readonly property bool isSway: (Quickshell.env("SWAYSOCK") || "") !== ""
    function g(cp) { return String.fromCodePoint(cp) }   // символ из Nerd Font

    // ---------- состояние ----------
    property string wallpaper: "/usr/share/backgrounds/ssabitov/sunset.png"
    property var wallpapers: []
    property bool launcherOpen: false
    property bool ccOpen: false
    property bool menuOpen: false
    property bool wallOpen: false
    property bool aboutOpen: false
    property bool powerOpen: false
    readonly property bool anyOpen: launcherOpen || ccOpen || menuOpen || wallOpen || aboutOpen || powerOpen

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
    property var about: []

    property string toastText: ""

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
    function toast(t) { toastText = t; toastTimer.restart() }
    function speed(kb) { return kb >= 1024 ? (kb / 1024).toFixed(1) + " MB/s" : kb + " KB/s" }
    function run(cmd) { Quickshell.execDetached(cmd) }

    function launch(app) {
        closeAll()
        if (app.action === "wallpapers") { open("wallOpen"); return }
        if (app.action === "settings")   { open("ccOpen");   return }
        if (app.action === "about")      { open("aboutOpen"); return }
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

    // ---------- приложения ----------
    // icon — имя иконки из темы Papirus; cmd — команда (null = пока только для вида)
    readonly property var apps: [
        { name: "Chrome",     icon: "google-chrome",              cmd: ["google-chrome-stable"] },
        { name: "Firefox",    icon: "firefox",                    cmd: ["firefox"] },
        { name: "Edge",       icon: "microsoft-edge",             cmd: null },
        { name: "Opera",      icon: "opera",                      cmd: null },
        { name: "Файлы",      icon: "system-file-manager",        cmd: ["thunar"] },
        { name: "Настройки",  icon: "preferences-system",         cmd: null, action: "settings" },
        { name: "Терминал",   icon: "utilities-terminal",         cmd: ["ssabitov-term"] },
        { name: "VS Code",    icon: "visual-studio-code",         cmd: null },
        { name: "GitHub",     icon: "github-desktop",             cmd: null },
        { name: "Магазин",    icon: "system-software-install",    cmd: null },
        { name: "Камера",     icon: "cheese",                     cmd: null },
        { name: "Фото",       icon: "multimedia-photo-viewer",    cmd: null },
        { name: "Музыка",     icon: "multimedia-audio-player",    cmd: null },
        { name: "Видео",      icon: "multimedia-video-player",    cmd: null },
        { name: "Почта",      icon: "internet-mail",              cmd: null },
        { name: "Календарь",  icon: "office-calendar",            cmd: null },
        { name: "Часы",       icon: "preferences-system-time",    cmd: null },
        { name: "Карты",      icon: "maps",                       cmd: null },
        { name: "Заметки",    icon: "accessories-text-editor",    cmd: null },
        { name: "Сообщения",  icon: "internet-chat",              cmd: null },
        { name: "Discord",    icon: "discord",                    cmd: null },
        { name: "Spotify",    icon: "spotify",                    cmd: null },
        { name: "Калькулятор",icon: "accessories-calculator",     cmd: null },
        { name: "Облако",     icon: "folder-cloud",               cmd: null },
        { name: "Обои",       icon: "preferences-desktop-wallpaper", cmd: null, action: "wallpapers" },
        { name: "Монитор",    icon: "utilities-system-monitor",   cmd: null },
        { name: "Telegram",   icon: "telegram",                   cmd: null },
        { name: "Steam",      icon: "steam",                      cmd: null },
        { name: "Wine",       icon: "wine",                       cmd: ["winecfg"] },
        { name: "Архивы",     icon: "file-roller",                cmd: null },
        { name: "Скриншот",   icon: "applets-screenshooter",      cmd: null },
        { name: "О системе",  icon: "help-about",                 cmd: null, action: "about" }
    ]
    readonly property var dockApps: [
        { name: "Chrome",   icon: "google-chrome",       cmd: ["google-chrome-stable"] },
        { name: "Firefox",  icon: "firefox",             cmd: ["firefox"] },
        { name: "Edge",     icon: "microsoft-edge",      cmd: null },
        { name: "Spotify",  icon: "spotify",             cmd: null },
        { name: "VS Code",  icon: "visual-studio-code",  cmd: null },
        { name: "Терминал", icon: "utilities-terminal",  cmd: ["ssabitov-term"] },
        { name: "Файлы",    icon: "system-file-manager", cmd: ["thunar"] }
    ]

    // ---------- процессы ----------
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
                }
            }
        }
    }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: stats.running = true }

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

    // сохранённые обои (меняются и командой ssabitov-wallpaper)
    FileView {
        id: wallFile
        path: root.home + "/.config/ssabitov/wallpaper"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const t = text().trim(); if (t !== "") root.wallpaper = t }
    }

    Timer { id: toastTimer; interval: 2600; onTriggered: root.toastText = "" }

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // управление из терминала и горячих клавиш: ssabitov-shell launcher
    IpcHandler {
        target: "shell"
        function launcher(): void { root.open("launcherOpen") }
        function wallpapers(): void { root.open("wallOpen") }
        function control(): void { root.open("ccOpen") }
        function setWallpaper(path: string): void { root.setWallpaper(path) }
    }

    // =================================================================
    //  Компоненты
    // =================================================================

    // Иконка приложения: из темы, а если её нет — цветная плитка с буквой
    component AppIcon: Item {
        id: ai
        property string icon: ""
        property string label: "?"
        property int size: 48
        width: size; height: size
        readonly property int hue: {
            let h = 0
            for (let i = 0; i < label.length; i++) h = (h * 31 + label.charCodeAt(i)) % 360
            return h
        }
        Image {
            id: img
            anchors.fill: parent
            source: ai.icon !== "" ? Quickshell.iconPath(ai.icon, true) : ""
            sourceSize: Qt.size(ai.size * 2, ai.size * 2)
            smooth: true
            mipmap: true
            visible: status === Image.Ready
        }
        Rectangle {
            anchors.fill: parent
            visible: !img.visible
            radius: ai.size * 0.24
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.hsla(ai.hue / 360, 0.65, 0.62, 1) }
                GradientStop { position: 1; color: Qt.hsla(ai.hue / 360, 0.7, 0.42, 1) }
            }
            Text {
                anchors.centerIn: parent
                text: ai.label.charAt(0)
                color: "white"
                font.pixelSize: ai.size * 0.46
                font.bold: true
            }
        }
    }

    // Кнопка-значок в панели
    component BarIcon: Item {
        id: bi
        property string glyph: ""
        property color tint: "#f2f4ff"
        signal clicked()
        width: 26; height: 24
        Rectangle {
            anchors.fill: parent; radius: 6
            color: bim.containsMouse ? "#33ffffff" : "transparent"
        }
        Text {
            anchors.centerIn: parent
            text: bi.glyph
            color: bi.tint
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 15
        }
        MouseArea { id: bim; anchors.fill: parent; hoverEnabled: true; onClicked: bi.clicked() }
    }

    // Ползунок (громкость, яркость)
    component SSlider: Item {
        id: sl
        property int value: 50
        property string glyph: ""
        signal moved(int v)
        signal released(int v)
        height: 30
        Rectangle {
            id: track
            anchors.fill: parent; radius: 15
            color: "#33ffffff"
            Rectangle {
                width: Math.max(height, track.width * sl.value / 100)
                height: parent.height; radius: 15
                color: "#f2f4ff"
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: sl.glyph; color: "#30344a"
                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15
            }
        }
        MouseArea {
            anchors.fill: parent
            function upd(mx) { sl.value = Math.max(0, Math.min(100, Math.round(mx / width * 100))); sl.moved(sl.value) }
            onPressed: m => upd(m.x)
            onPositionChanged: m => { if (pressed) upd(m.x) }
            onReleased: sl.released(sl.value)
        }
    }

    // Плитка-переключатель в пункте управления
    component Tile: Rectangle {
        id: tl
        property string glyph: ""
        property string title: ""
        property string sub: ""
        property bool active: false
        signal toggled()
        height: 58; radius: 16
        color: tlm.containsMouse ? "#2bffffff" : "#1fffffff"
        Rectangle {
            id: dot
            x: 10; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: tl.active ? "#3d8bff" : "#40ffffff"
            Text {
                anchors.centerIn: parent; text: tl.glyph; color: "white"
                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17
            }
        }
        Column {
            anchors.left: dot.right; anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            Text { text: tl.title; color: "#f2f4ff"; font.pixelSize: 13; font.bold: true }
            Text { text: tl.sub; color: "#a8b0c8"; font.pixelSize: 11 }
        }
        MouseArea { id: tlm; anchors.fill: parent; hoverEnabled: true; onClicked: tl.toggled() }
    }

    // Пункт меню
    component MenuItem: Rectangle {
        id: mi
        property string text: ""
        property string hint: ""
        signal clicked()
        width: parent ? parent.width : 220
        height: 30; radius: 7
        color: mim.containsMouse ? "#3d8bff" : "transparent"
        Text {
            anchors.left: parent.left; anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: mi.text; color: "#f2f4ff"; font.pixelSize: 13
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: mi.hint; color: mim.containsMouse ? "#e0e8ff" : "#7d859c"; font.pixelSize: 12
        }
        MouseArea { id: mim; anchors.fill: parent; hoverEnabled: true; onClicked: mi.clicked() }
    }

    // =================================================================
    //  ОБОИ (самый нижний слой)
    // =================================================================
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "ssabitov-wallpaper"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            Image {
                anchors.fill: parent
                source: "file://" + root.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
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
            anchors { top: true; left: true; right: true }
            implicitHeight: 30
            color: root.barBg

            // слева: логотип и монитор системы
            Row {
                anchors.left: parent.left; anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Rectangle {
                    width: 26; height: 22; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: logoMa.containsMouse || root.menuOpen ? "#33ffffff" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "S"; color: root.fg
                        font.family: root.uiFont; font.pixelSize: 17; font.weight: Font.Black
                    }
                    MouseArea { id: logoMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.open("menuOpen") }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.fg
                    font.family: root.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                    text: "CPU " + root.cpu + "%   |   RAM " + root.ram + "%   |   SSD " + root.ssd + "%   |   ↑ "
                          + root.speed(root.tx) + "   ↓ " + root.speed(root.rx)
                }
            }

            // по центру: дата и время
            Text {
                anchors.centerIn: parent
                color: root.fg
                font.family: root.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                text: {
                    const d = clock.date.toLocaleString(Qt.locale("ru_RU"), "ddd, d MMMM")
                    return d.charAt(0).toUpperCase() + d.slice(1) + "     " + Qt.formatDateTime(clock.date, "HH:mm")
                }
                MouseArea { anchors.fill: parent; onClicked: root.toast("Календарь — скоро в Ssabitov") }
            }

            // справа: значки состояния
            Row {
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                BarIcon { glyph: root.g(0xF0567); onClicked: root.toast("Камера не используется") }

                Rectangle {
                    width: 44; height: 20; radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.recording ? "#ff3b30" : root.accent
                    Row {
                        anchors.centerIn: parent; spacing: 3
                        Rectangle { width: 7; height: 2; radius: 1; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle { width: 10; height: 10; radius: 5; color: "transparent"; border.color: "white"; border.width: 2 }
                        Rectangle { width: 7; height: 2; radius: 1; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { root.recording = !root.recording; root.toast(root.recording ? "Запись экрана включена (демо)" : "Запись остановлена") }
                    }
                }

                BarIcon { glyph: root.g(root.wifiOn ? 0xF05A9 : 0xF05AA); onClicked: root.open("ccOpen") }
                BarIcon { glyph: root.g(root.btOn ? 0xF00AF : 0xF00B2); onClicked: root.open("ccOpen") }
                BarIcon { glyph: root.g(0xF0594); tint: root.dnd ? "#b48cff" : root.fg; onClicked: { root.dnd = !root.dnd; root.toast(root.dnd ? "Не беспокоить: вкл" : "Не беспокоить: выкл") } }
                BarIcon { glyph: root.g(root.volume === 0 ? 0xF0581 : 0xF057E); onClicked: root.open("ccOpen") }
                BarIcon { glyph: root.g(0xF0425); onClicked: root.open("powerOpen") }
            }
        }
    }

    // =================================================================
    //  ДОК
    // =================================================================
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: dockWin
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "ssabitov-dock"
            anchors { bottom: true }
            implicitWidth: dockBg.width + 40
            implicitHeight: 120
            exclusiveZone: 78
            color: "transparent"
            mask: Region { item: dockBg }

            Rectangle {
                id: dockBg
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                height: 66
                width: dockRow.width + 24
                radius: 22
                color: "#8c1a1c26"
                border.color: "#33ffffff"; border.width: 1
            }

            Row {
                id: dockRow
                anchors.horizontalCenter: dockBg.horizontalCenter
                anchors.bottom: dockBg.bottom; anchors.bottomMargin: 9
                spacing: 8
                HoverHandler { id: dockHover }

                Repeater {
                    // лаунчер + закреплённые + разделитель + корзина
                    model: [{ name: "Приложения", icon: "", kind: "launcher" }]
                           .concat(root.dockApps)
                           .concat([{ kind: "sep" }, { name: "Корзина", icon: "user-trash", kind: "trash" }])

                    Item {
                        id: cell
                        required property var modelData
                        readonly property bool sep: modelData.kind === "sep"
                        width: sep ? 1 : 48; height: 48
                        readonly property real dist: Math.abs(dockHover.point.position.x - (x + width / 2))
                        readonly property real zoom: (!sep && dockHover.hovered) ? 1 + 0.5 * Math.max(0, 1 - dist / 110) : 1
                        z: zoom

                        Rectangle {
                            visible: cell.sep
                            width: 1; height: 40; anchors.centerIn: parent
                            color: "#40ffffff"
                        }

                        Item {
                            id: iconBox
                            visible: !cell.sep
                            anchors.fill: parent
                            transformOrigin: Item.Bottom
                            scale: cell.zoom
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            // кнопка лаунчера: сетка точек
                            Rectangle {
                                visible: cell.modelData.kind === "launcher"
                                anchors.fill: parent; radius: 12
                                color: "#33ffffff"
                                Grid {
                                    anchors.centerIn: parent
                                    columns: 3; spacing: 4
                                    Repeater {
                                        model: 9
                                        Rectangle {
                                            required property int index
                                            width: 8; height: 8; radius: 4
                                            color: ["#ff5f57", "#febc2e", "#28c840", "#3d8bff", "#b48cff", "#ff8a3d", "#5ad8ff", "#ff6bb5", "#f2f4ff"][index]
                                        }
                                    }
                                }
                            }
                            AppIcon {
                                visible: cell.modelData.kind !== "launcher"
                                anchors.fill: parent
                                size: 48
                                icon: cell.modelData.icon || ""
                                label: cell.modelData.name || "?"
                            }
                        }

                        // подпись при наведении
                        Rectangle {
                            visible: !cell.sep && cellMa.containsMouse
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: -46
                            width: tip.width + 16; height: 24; radius: 7
                            color: "#e6161821"
                            Text { id: tip; anchors.centerIn: parent; text: cell.modelData.name || ""; color: root.fg; font.pixelSize: 12 }
                        }

                        MouseArea {
                            id: cellMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !cell.sep
                            onClicked: {
                                const k = cell.modelData.kind
                                if (k === "launcher") root.open("launcherOpen")
                                else if (k === "trash") root.toast("Корзина пуста")
                                else root.launch(cell.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    //  ВСПЛЫВАЮЩИЕ ОКНА: лаунчер, пункт управления, меню, обои, о системе
    // =================================================================
    PanelWindow {
        id: overlay
        screen: Quickshell.screens[0]
        visible: root.anyOpen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ssabitov-overlay"
        WlrLayershell.keyboardFocus: root.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        // клик мимо окна — закрыть
        MouseArea { anchors.fill: parent; onClicked: root.closeAll() }

        Item {
            anchors.fill: parent
            focus: !root.launcherOpen
            Keys.onEscapePressed: root.closeAll()
        }

        // ---------- ЛАУНЧЕР ----------
        Item {
            id: launcher
            anchors.fill: parent
            visible: root.launcherOpen
            property string query: ""
            property int page: 0
            readonly property int perPage: 24
            readonly property var filtered: root.apps.filter(a => a.name.toLowerCase().indexOf(query.toLowerCase()) !== -1)
            readonly property int pages: Math.max(1, Math.ceil(filtered.length / perPage))

            onVisibleChanged: if (visible) { search.text = ""; page = 0; search.forceActiveFocus() }
            onQueryChanged: page = 0

            // «размытые» обои: картинка в низком разрешении, растянутая на экран
            Image {
                anchors.fill: parent
                source: "file://" + root.wallpaper
                sourceSize: Qt.size(64, 36)
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
            Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.35 }

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeAll()
                onWheel: w => {
                    if (w.angleDelta.y < 0) launcher.page = Math.min(launcher.pages - 1, launcher.page + 1)
                    else launcher.page = Math.max(0, launcher.page - 1)
                }
            }

            // поиск
            Rectangle {
                id: searchBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: 60
                width: 420; height: 38; radius: 19
                color: "#33000000"
                border.color: "#59ffffff"; border.width: 1
                Text {
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    text: root.g(0xF0349); color: root.dim
                    font.family: root.iconFont; font.pixelSize: 16
                }
                TextInput {
                    id: search
                    x: 44; width: parent.width - 60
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
                    x: 44; anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "Поиск приложений"; color: root.dim
                    font.family: root.uiFont; font.pixelSize: 15
                }
            }

            // сетка приложений 6 × 4
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: searchBox.bottom; anchors.topMargin: 44
                columns: 6
                columnSpacing: 52
                rowSpacing: 26

                Repeater {
                    model: launcher.filtered.slice(launcher.page * launcher.perPage, (launcher.page + 1) * launcher.perPage)
                    Item {
                        id: appCell
                        required property var modelData
                        width: 120; height: 132
                        AppIcon {
                            id: bigIcon
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 96
                            icon: appCell.modelData.icon
                            label: appCell.modelData.name
                            scale: appMa.pressed ? 0.9 : (appMa.containsMouse ? 1.06 : 1)
                            Behavior on scale { NumberAnimation { duration: 90 } }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: bigIcon.bottom; anchors.topMargin: 8
                            text: appCell.modelData.name
                            color: root.fg
                            font.family: root.uiFont; font.pixelSize: 15; font.weight: Font.Medium
                            style: Text.Raised; styleColor: "#80000000"
                        }
                        MouseArea { id: appMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.launch(appCell.modelData) }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: launcher.filtered.length === 0
                text: "Ничего не найдено"
                color: root.dim; font.family: root.uiFont; font.pixelSize: 18
            }

            // точки страниц
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 120
                spacing: 12
                visible: launcher.pages > 1
                Repeater {
                    model: launcher.pages
                    Rectangle {
                        required property int index
                        width: 9; height: 9; radius: 5
                        color: index === launcher.page ? "#f2f4ff" : "#66ffffff"
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: launcher.page = index }
                    }
                }
            }
        }

        // ---------- ПУНКТ УПРАВЛЕНИЯ ----------
        Rectangle {
            visible: root.ccOpen
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 38
            width: 340; height: ccCol.height + 28; radius: 20
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            MouseArea { anchors.fill: parent }   // не закрывать при клике внутри

            Column {
                id: ccCol
                x: 14; y: 14
                width: parent.width - 28
                spacing: 10

                Grid {
                    columns: 2; spacing: 10; width: parent.width
                    Tile {
                        width: (ccCol.width - 10) / 2
                        glyph: root.g(root.wifiOn ? 0xF05A9 : 0xF05AA); title: "Wi-Fi"
                        sub: root.wifiOn ? "Подключено" : "Выкл."; active: root.wifiOn
                        onToggled: { root.wifiOn = !root.wifiOn; root.run(["nmcli", "radio", "wifi", root.wifiOn ? "on" : "off"]) }
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        glyph: root.g(root.btOn ? 0xF00AF : 0xF00B2); title: "Bluetooth"
                        sub: root.btOn ? "Вкл." : "Выкл."; active: root.btOn
                        onToggled: { root.btOn = !root.btOn; root.run(["bluetoothctl", "power", root.btOn ? "on" : "off"]) }
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        glyph: root.g(0xF0594); title: "Не беспокоить"
                        sub: root.dnd ? "Вкл." : "Выкл."; active: root.dnd
                        onToggled: root.dnd = !root.dnd
                    }
                    Tile {
                        width: (ccCol.width - 10) / 2
                        glyph: root.g(0xF02E9); title: "Обои"
                        sub: "Сменить"; active: false
                        onToggled: root.open("wallOpen")
                    }
                }

                Text { text: "Звук"; color: root.dim; font.pixelSize: 12 }
                SSlider {
                    width: parent.width
                    glyph: root.g(0xF057E)
                    value: root.volume
                    onMoved: v => root.volume = v
                    onReleased: v => root.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v + "%"])
                }
                Text { text: "Яркость"; color: root.dim; font.pixelSize: 12 }
                SSlider {
                    width: parent.width
                    glyph: root.g(0xF00DF)
                    value: root.brightness
                    onMoved: v => root.brightness = v
                    onReleased: v => root.run(["brightnessctl", "set", v + "%"])
                }

                Row {
                    spacing: 10
                    Repeater {
                        model: [
                            { g: 0xF0493, t: "Настройки", a: "settings" },
                            { g: 0xF02FC, t: "О системе", a: "about" },
                            { g: 0xF0425, t: "Питание",   a: "power" }
                        ]
                        Rectangle {
                            required property var modelData
                            width: (ccCol.width - 20) / 3; height: 54; radius: 14
                            color: btnMa.containsMouse ? "#2bffffff" : "#1fffffff"
                            Column {
                                anchors.centerIn: parent; spacing: 2
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.g(modelData.g); color: root.fg; font.family: root.iconFont; font.pixelSize: 18 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: root.dim; font.pixelSize: 11 }
                            }
                            MouseArea {
                                id: btnMa; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    if (modelData.a === "about") root.open("aboutOpen")
                                    else if (modelData.a === "power") root.open("powerOpen")
                                    else root.toast("Настройки — скоро в Ssabitov")
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---------- МЕНЮ ЛОГОТИПА ----------
        Rectangle {
            visible: root.menuOpen
            x: 8; y: 34
            width: 250; height: menuCol.height + 12; radius: 12
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            MouseArea { anchors.fill: parent }
            Column {
                id: menuCol
                x: 6; y: 6; width: parent.width - 12
                MenuItem { text: "Об этой системе"; onClicked: root.open("aboutOpen") }
                Rectangle { width: parent.width; height: 1; color: "#26ffffff" }
                MenuItem { text: "Приложения"; hint: "Super+D"; onClicked: root.open("launcherOpen") }
                MenuItem { text: "Обои…"; hint: "Super+W"; onClicked: root.open("wallOpen") }
                MenuItem { text: "Пункт управления"; onClicked: root.open("ccOpen") }
                MenuItem { text: "Терминал"; hint: "Super+Enter"; onClicked: { root.closeAll(); root.run(["ssabitov-term"]) } }
                Rectangle { width: parent.width; height: 1; color: "#26ffffff" }
                MenuItem { text: "Перезагрузить…"; onClicked: root.run(["systemctl", "reboot"]) }
                MenuItem { text: "Выключить…"; onClicked: root.run(["systemctl", "poweroff"]) }
                MenuItem {
                    text: "Выйти"; hint: "Super+Shift+E"
                    onClicked: root.run(root.isSway ? ["swaymsg", "exit"] : ["hyprctl", "dispatch", "exit"])
                }
            }
        }

        // ---------- ПИТАНИЕ ----------
        Rectangle {
            visible: root.powerOpen
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 38
            width: 220; height: powCol.height + 12; radius: 12
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            MouseArea { anchors.fill: parent }
            Column {
                id: powCol
                x: 6; y: 6; width: parent.width - 12
                MenuItem { text: "Заблокировать"; onClicked: root.toast("Блокировка — скоро в Ssabitov") }
                MenuItem { text: "Выйти"; onClicked: root.run(root.isSway ? ["swaymsg", "exit"] : ["hyprctl", "dispatch", "exit"]) }
                MenuItem { text: "Перезагрузить"; onClicked: root.run(["systemctl", "reboot"]) }
                MenuItem { text: "Выключить"; onClicked: root.run(["systemctl", "poweroff"]) }
            }
        }

        // ---------- ВЫБОР ОБОЕВ ----------
        Rectangle {
            visible: root.wallOpen
            anchors.centerIn: parent
            width: 760; height: 520; radius: 20
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            MouseArea { anchors.fill: parent }

            Text {
                x: 22; y: 18
                text: "Обои"; color: root.fg
                font.family: root.uiFont; font.pixelSize: 20; font.bold: true
            }
            Text {
                x: 22; y: 46
                text: "Свои картинки клади в папку ~/Pictures/Wallpapers (png, jpg, webp)"
                color: root.dim; font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 18
                spacing: 8
                Repeater {
                    model: [{ t: "Открыть папку", a: "open" }, { t: "Обновить", a: "refresh" }, { t: "Готово", a: "close" }]
                    Rectangle {
                        required property var modelData
                        width: bt.width + 22; height: 28; radius: 8
                        color: modelData.a === "close" ? root.blue : (wbm.containsMouse ? "#33ffffff" : "#1fffffff")
                        Text { id: bt; anchors.centerIn: parent; text: modelData.t; color: "white"; font.pixelSize: 12 }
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
                x: 18; y: 76
                width: parent.width - 36; height: parent.height - 94
                contentHeight: wallGrid.height
                clip: true
                Grid {
                    id: wallGrid
                    columns: 3; spacing: 14
                    Repeater {
                        model: root.wallpapers
                        Rectangle {
                            id: wcell
                            required property var modelData
                            width: (760 - 36 - 28) / 3; height: width * 9 / 16
                            radius: 12
                            color: "#1fffffff"
                            border.width: root.wallpaper === modelData ? 3 : (wma.containsMouse ? 2 : 0)
                            border.color: root.wallpaper === modelData ? root.blue : "#80ffffff"
                            Image {
                                anchors.fill: parent; anchors.margins: 4
                                source: "file://" + wcell.modelData
                                sourceSize: Qt.size(320, 180)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            MouseArea { id: wma; anchors.fill: parent; hoverEnabled: true; onClicked: root.setWallpaper(wcell.modelData) }
                        }
                    }
                }
            }
        }

        // ---------- О СИСТЕМЕ ----------
        Rectangle {
            visible: root.aboutOpen
            anchors.centerIn: parent
            width: 380; height: 400; radius: 20
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            MouseArea { anchors.fill: parent }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30; spacing: 8
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 96; height: 96; radius: 26
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#ff9a3d" }
                        GradientStop { position: 1; color: "#3d5bff" }
                    }
                    Text { anchors.centerIn: parent; text: "S"; color: "white"; font.family: root.uiFont; font.pixelSize: 58; font.weight: Font.Black }
                }
                Item { width: 1; height: 6 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ssabitov OS"; color: root.fg; font.family: root.uiFont; font.pixelSize: 24; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Версия 0.2 «Sunset»"; color: root.dim; font.pixelSize: 13 }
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
                        spacing: 8
                        Text { width: 100; horizontalAlignment: Text.AlignRight; text: modelData[0]; color: root.dim; font.pixelSize: 12 }
                        Text { width: 200; text: modelData[1]; color: root.fg; font.pixelSize: 12; elide: Text.ElideRight }
                    }
                }
            }
        }
    }

    // =================================================================
    //  УВЕДОМЛЕНИЕ (тост)
    // =================================================================
    PanelWindow {
        screen: Quickshell.screens[0]
        visible: root.toastText !== "" && !root.dnd
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ssabitov-toast"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; right: true }
        margins { top: 40; right: 12 }
        implicitWidth: toastBox.width
        implicitHeight: 56
        color: "transparent"
        Rectangle {
            id: toastBox
            width: Math.max(260, toastLbl.width + 70); height: 56; radius: 16
            color: root.panelBg
            border.color: "#26ffffff"; border.width: 1
            Rectangle {
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32; radius: 9
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ff9a3d" }
                    GradientStop { position: 1; color: "#3d5bff" }
                }
                Text { anchors.centerIn: parent; text: "S"; color: "white"; font.bold: true; font.pixelSize: 17 }
            }
            Text {
                id: toastLbl
                x: 56; anchors.verticalCenter: parent.verticalCenter
                text: root.toastText; color: root.fg
                font.family: root.uiFont; font.pixelSize: 13
            }
        }
    }
}
