// =====================================================================
//  Ssabitov Store — программы в один клик (pacman + Flathub)
//  Поиск, подборка популярных программ, установленные, обновления.
//  Устанавливает ssabitov-pkg через sudo (пароль спрашивается один раз).
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Ssabitov Store"
        w0: 1120; h0: 720
        minimumSize: Qt.size(560, 460)
        bgColor: Theme.light ? "#f3f3f7" : "#12131a"
        cornerRad: 16

        Item {
            id: st
            anchors.fill: parent
            property string page: Quickshell.env("SSABITOV_STORE_PAGE") || "home"   // home | search | installed | updates
            property string query: ""
            property string cat: "Все"
            property var found: []
            property bool searching: false
            property var inst: ({})               // "src:id" → true
            property var installedList: []
            property var updatesList: []
            property bool loadingInst: false
            property bool loadingUpd: false
            property string fp: "?"                // none | noremote | noindex | ready
            property bool live: false
            property string pw: ""                 // пароль — только в памяти, пока открыт Store
            property var job: null                 // {src, id, name, act}
            property int jobP: 0
            property string jobText: ""
            property var queue: []
            property var askFor: null              // действие ждёт пароль
            property string pwErr: ""
            readonly property bool narrow: width < 820

            // ---------- подборка ----------
            readonly property var cats: ["Все", "Общение", "Игры", "Разработка", "Мультимедиа", "Графика", "Офис", "Интернет", "Утилиты"]
            readonly property var featured: [
                { src: "flatpak", id: "org.telegram.desktop", name: "Telegram", desc: "Быстрый мессенджер с облачной синхронизацией", icon: "telegram", cat: "Общение", c: "#2aabee" },
                { src: "flatpak", id: "com.discordapp.Discord", name: "Discord", desc: "Голосовой чат и сообщества для игроков", icon: "discord", cat: "Общение", c: "#5865f2" },
                { src: "flatpak", id: "com.valvesoftware.Steam", name: "Steam", desc: "Тысячи игр, Proton для Windows-игр", icon: "steam", cat: "Игры", c: "#1b2838" },
                { src: "flatpak", id: "com.visualstudio.code", name: "Visual Studio Code", desc: "Редактор кода от Microsoft", icon: "visual-studio-code", cat: "Разработка", c: "#007acc" },
                { src: "flatpak", id: "com.obsproject.Studio", name: "OBS Studio", desc: "Запись экрана и стримы", icon: "com.obsproject.Studio", cat: "Мультимедиа", c: "#302e31" },
                { src: "flatpak", id: "com.spotify.Client", name: "Spotify", desc: "Музыка и подкасты", icon: "spotify", cat: "Мультимедиа", c: "#1db954" },
                { src: "flatpak", id: "com.google.Chrome", name: "Google Chrome", desc: "Браузер Google", icon: "google-chrome", cat: "Интернет", c: "#4285f4" },
                { src: "pacman", id: "firefox", name: "Firefox", desc: "Свободный браузер Mozilla", icon: "firefox", cat: "Интернет", c: "#ff7139" },
                { src: "pacman", id: "vlc", name: "VLC", desc: "Плеер для любых видео и музыки", icon: "vlc", cat: "Мультимедиа", c: "#ff8800" },
                { src: "pacman", id: "gimp", name: "GIMP", desc: "Редактор фотографий и графики", icon: "gimp", cat: "Графика", c: "#5c5543" },
                { src: "pacman", id: "krita", name: "Krita", desc: "Цифровое рисование", icon: "krita", cat: "Графика", c: "#3babff" },
                { src: "pacman", id: "blender", name: "Blender", desc: "3D-моделирование и анимация", icon: "blender", cat: "Графика", c: "#ea7600" },
                { src: "pacman", id: "libreoffice-fresh", name: "LibreOffice", desc: "Документы, таблицы, презентации", icon: "libreoffice-main", cat: "Офис", c: "#18a303" },
                { src: "pacman", id: "obsidian", name: "Obsidian", desc: "Заметки и база знаний", icon: "obsidian", cat: "Офис", c: "#7c3aed" },
                { src: "flatpak", id: "us.zoom.Zoom", name: "Zoom", desc: "Видеозвонки и уроки", icon: "Zoom", cat: "Общение", c: "#2d8cff" },
                { src: "pacman", id: "kdenlive", name: "Kdenlive", desc: "Монтаж видео", icon: "kdenlive", cat: "Мультимедиа", c: "#527eb2" },
                { src: "pacman", id: "audacity", name: "Audacity", desc: "Запись и обработка звука", icon: "audacity", cat: "Мультимедиа", c: "#0000cc" },
                { src: "flatpak", id: "com.heroicgameslauncher.hgl", name: "Heroic", desc: "Игры Epic Games и GOG", icon: "com.heroicgameslauncher.hgl", cat: "Игры", c: "#8a2be2" },
                { src: "flatpak", id: "org.prismlauncher.PrismLauncher", name: "Prism Launcher", desc: "Minecraft: версии и моды", icon: "org.prismlauncher.PrismLauncher", cat: "Игры", c: "#4a8f3c" },
                { src: "flatpak", id: "net.lutris.Lutris", name: "Lutris", desc: "Все игры в одном месте", icon: "lutris", cat: "Игры", c: "#ff9900" },
                { src: "flatpak", id: "io.github.shiftey.Desktop", name: "GitHub Desktop", desc: "Git без командной строки", icon: "github-desktop", cat: "Разработка", c: "#24292f" },
                { src: "pacman", id: "qbittorrent", name: "qBittorrent", desc: "Загрузка торрентов", icon: "qbittorrent", cat: "Интернет", c: "#3b82c4" },
                { src: "pacman", id: "thunderbird", name: "Thunderbird", desc: "Почта и календарь", icon: "thunderbird", cat: "Интернет", c: "#0a84ff" },
                { src: "flatpak", id: "com.anydesk.Anydesk", name: "AnyDesk", desc: "Удалённый доступ к компьютеру", icon: "anydesk", cat: "Утилиты", c: "#ef443b" },
                { src: "pacman", id: "keepassxc", name: "KeePassXC", desc: "Менеджер паролей", icon: "keepassxc", cat: "Утилиты", c: "#6cac4d" },
                { src: "pacman", id: "gnome-disk-utility", name: "Диски", desc: "Флешки, разделы, образы", icon: "gnome-disks", cat: "Утилиты", c: "#8e8e93" }
            ]
            readonly property var shownFeatured: cat === "Все" ? featured : featured.filter(a => a.cat === cat)

            function key(a) { return a.src + ":" + a.id }
            function isInst(a) { return !!inst[key(a)] }
            function busyWith(a) { return job && job.src === a.src && job.id === a.id }
            function queued(a) { return queue.some(q => q.src === a.src && q.id === a.id) }

            Component.onCompleted: {
                App.q("[ -d /run/archiso ] && echo live", o => st.live = o[0] === "live")
                refreshState()
                checkFlathub()
                if (page === "installed") loadInstalled()
                if (page === "updates") loadUpdates()
                input.forceActiveFocus()
            }
            function checkFlathub() {
                App.query(["ssabitov-pkg", "fpstate"], o => {
                    st.fp = o[0] || "none"
                    if (st.fp === "noremote" || st.fp === "noindex") {
                        st.fp = "loading"
                        App.query(["sudo", "-n", "/usr/local/bin/ssabitov-pkg", "setup"], (o2, c) => { st.fp = c === 0 ? "ready" : "error"; if (st.query !== "") st.search() })
                    }
                })
            }
            function refreshState() {
                App.query(["ssabitov-pkg", "state"].concat(featured.map(a => a.id)), o => {
                    const m = Object.assign({}, st.inst)
                    for (const l of o) { const p = l.split("\t"); if (p.length >= 3) m[p[0] + ":" + p[1]] = p[2] === "1" }
                    st.inst = m
                })
            }
            function search() {
                const q = query.trim()
                if (q === "") { page = "home"; return }
                page = "search"; searching = true
                App.query(["ssabitov-pkg", "search", q], o => {
                    if (q !== st.query.trim()) return
                    const r = [], m = Object.assign({}, st.inst)
                    for (const l of o) {
                        const p = l.split("\t")
                        if (p.length < 6) continue
                        const it = { src: p[0], id: p[1], name: p[2], ver: p[3], desc: p[5], icon: p[0] === "flatpak" ? p[1] : p[1] }
                        m[p[0] + ":" + p[1]] = p[4] === "1"
                        r.push(it)
                    }
                    // точные совпадения — выше
                    const ql = q.toLowerCase()
                    r.sort((a, b) => (b.name.toLowerCase() === ql) - (a.name.toLowerCase() === ql) || (b.name.toLowerCase().indexOf(ql) === 0) - (a.name.toLowerCase().indexOf(ql) === 0))
                    st.inst = m; st.found = r; st.searching = false
                })
            }
            function loadInstalled() {
                loadingInst = true
                App.query(["ssabitov-pkg", "installed"], o => {
                    const r = [], m = Object.assign({}, st.inst)
                    for (const l of o) { const p = l.split("\t"); if (p.length >= 6) { r.push({ src: p[0], id: p[1], name: p[2], ver: p[3], desc: p[5], icon: p[1] }); m[p[0] + ":" + p[1]] = true } }
                    st.installedList = r; st.inst = m; st.loadingInst = false
                })
            }
            function loadUpdates() {
                loadingUpd = true
                App.query(["ssabitov-pkg", "updates"], o => {
                    const r = []
                    for (const l of o) { const p = l.split("\t"); if (p.length >= 4) r.push({ src: p[0], id: p[1], from: p[2], to: p[3] }) }
                    st.updatesList = r; st.loadingUpd = false
                })
            }

            // ---------- установка / удаление ----------
            function act(a, what) {
                const j = { src: a.src, id: a.id, name: a.name, act: what }
                if (job) { if (!queued(a)) queue = queue.concat([j]); return }
                begin(j)
            }
            function begin(j) {
                if (pw === "") { askFor = j; pwErr = ""; pwField.text = ""; pwField.forceActiveFocus(); return }
                job = j; jobP = 0; jobText = j.act === "remove" ? "Удаление…" : j.act === "upgrade" ? "Обновление системы…" : "Подготовка…"
                runner.errText = ""; runner.okSeen = false
                runner.environment = { "SSABITOV_PW": pw }
                runner.command = ["sh", "-c", 'printf "%s\\n" "$SSABITOV_PW" | sudo -S -p "" /usr/local/bin/ssabitov-pkg "$@"', "sh"]
                    .concat(j.act === "upgrade" ? ["upgrade"] : [j.act, j.src, j.id])
                runner.running = true
            }
            function next() {
                if (queue.length === 0) return
                const j = queue[0]; queue = queue.slice(1); begin(j)
            }
            function launch(a) {
                if (a.src === "flatpak") App.run(["flatpak", "run", a.id])
                else App.q('f=$(pacman -Qlq "' + a.id.replace(/[^a-z0-9@._+-]/g, "") + '" 2>/dev/null | grep -m1 "^/usr/share/applications/.*\\.desktop$"); [ -n "$f" ] && gio launch "$f"', () => {})
            }
            Process {
                id: runner
                property string errText: ""
                property bool okSeen: false
                property bool authFail: false
                stdout: SplitParser {
                    onRead: l => {
                        if (l.indexOf("PROGRESS ") === 0) { const p = l.split(" "); st.jobP = parseInt(p[1]) || st.jobP; st.jobText = p.slice(2).join(" ") }
                        else if (l.indexOf("ERROR ") === 0) runner.errText = l.slice(6)
                        else if (l === "OK") runner.okSeen = true
                    }
                }
                stderr: SplitParser { onRead: l => { if (/incorrect|Sorry|no password|неверн/i.test(l)) runner.authFail = true } }
                onExited: code => {
                    const j = st.job
                    st.job = null
                    if (runner.authFail && !runner.okSeen) {
                        runner.authFail = false
                        st.pw = ""; st.pwErr = "Неверный пароль"; st.askFor = j
                        pwField.text = ""; pwField.forceActiveFocus()
                        return
                    }
                    if (runner.okSeen) {
                        App.run(["notify-send", "-a", "Ssabitov Store", "-i", "system-software-install",
                                 j.act === "remove" ? j.name + " удалено" : j.act === "upgrade" ? "Система обновлена" : j.name + " установлено",
                                 j.act === "install" ? "Найдите его в Launchpad или в поиске (Win+Пробел)" : ""])
                        const m = Object.assign({}, st.inst); m[j.src + ":" + j.id] = j.act === "install"; st.inst = m
                        if (st.page === "installed") st.loadInstalled()
                        if (j.act === "upgrade") st.loadUpdates()
                    } else {
                        App.run(["notify-send", "-a", "Ssabitov Store", "-i", "dialog-error", "Не получилось: " + j.name, runner.errText || "Проверьте подключение к интернету"])
                    }
                    st.next()
                }
            }

            // ================= ВИД =================
            // фон: мягкое цветное свечение
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.light ? "#eef0ff" : "#171a2c" }
                    GradientStop { position: 0.45; color: Theme.light ? "#f3f3f7" : "#12131a" }
                }
            }

            // ---------- левая колонка ----------
            Column {
                id: side
                x: 14; y: 8; width: st.narrow ? 58 : 210; spacing: 4
                Repeater {
                    model: [
                        { p: "home", t: "Главная", g: "⌂" },
                        { p: "search", t: "Поиск", g: "⌕" },
                        { p: "installed", t: "Установленные", g: "▤" },
                        { p: "updates", t: "Обновления", g: "↻" }
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property bool cur: st.page === modelData.p
                        width: side.width; height: 42; radius: 12
                        color: cur ? Theme.accent : (nm.containsMouse ? Theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text { x: st.narrow ? (parent.width - width) / 2 : 14; anchors.verticalCenter: parent.verticalCenter; text: modelData.g; color: cur ? "white" : Theme.dim; font.pixelSize: 18 }
                        Text { visible: !st.narrow; x: 44; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: cur ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.Medium }
                        Rectangle {
                            visible: modelData.p === "updates" && st.updatesList.length > 0
                            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 20; radius: 10; color: cur ? "white" : Theme.red
                            Text { anchors.centerIn: parent; text: st.updatesList.length; color: cur ? Theme.accent : "white"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold }
                        }
                        MouseArea {
                            id: nm; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                st.page = modelData.p
                                if (modelData.p === "search") input.forceActiveFocus()
                                if (modelData.p === "installed") st.loadInstalled()
                                if (modelData.p === "updates") st.loadUpdates()
                            }
                        }
                    }
                }
            }
            // источник: Flathub / Arch
            Column {
                visible: !st.narrow
                x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; width: side.width; spacing: 4
                Text { text: "Источники"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                Text { text: "● Arch Linux — проверенные пакеты"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
                Text {
                    text: "● Flathub — " + (st.fp === "ready" ? "подключён" : st.fp === "loading" ? "загрузка каталога…" : st.fp === "none" ? "нет Flatpak" : st.fp === "error" ? "нет интернета" : "…")
                    color: st.fp === "ready" ? Theme.dim : Theme.orange; font.family: Theme.font; font.pixelSize: 11
                }
            }

            // ---------- основная часть ----------
            Item {
                id: main
                anchors { left: side.right; leftMargin: 14; right: parent.right; rightMargin: 14; top: parent.top; topMargin: 8; bottom: jobBar.top }

                // поиск
                Rectangle {
                    id: sbox
                    width: parent.width; height: 44; radius: 22
                    color: Theme.light ? "#ffffff" : "#1f2130"
                    border.color: input.activeFocus ? Theme.accent : Theme.stroke; border.width: input.activeFocus ? 2 : 1
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; color: Theme.dim; font.pixelSize: 20 }
                    TextInput {
                        id: input
                        x: 44; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; clip: true; selectionColor: Theme.accent
                        onTextChanged: { st.query = text; searchT.restart() }
                        Keys.onReturnPressed: { searchT.stop(); st.search() }
                        Keys.onEscapePressed: text = ""
                    }
                    Text { x: 44; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: "Поиск программ: Telegram, OBS, Steam…"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 15 }
                    Timer { id: searchT; interval: 450; onTriggered: st.search() }
                }

                Flickable {
                    id: fl
                    anchors { top: sbox.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
                    contentHeight: pageCol.height + 20
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: pageCol
                        width: fl.width; spacing: 14

                        // ===== ГЛАВНАЯ =====
                        Rectangle {
                            visible: st.page === "home"
                            width: parent.width; height: 150; radius: 22
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#5e5ce6" }
                                GradientStop { position: 0.55; color: "#bf5af2" }
                                GradientStop { position: 1; color: "#ff375f" }
                            }
                            clip: true
                            Rectangle { x: parent.width - 300; y: 18; width: 190; height: 190; radius: 95; color: "#1fffffff" }
                            Rectangle { x: parent.width - 150; y: 64; width: 120; height: 120; radius: 60; color: "#1affffff" }
                            Column {
                                x: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 6; width: parent.width - 60
                                Text { text: "Ssabitov Store"; color: "white"; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Black }
                                Text { width: parent.width; wrapMode: Text.WordWrap; text: "Программы в один клик — без терминала. Тысячи приложений из Arch Linux и Flathub."; color: "#e8ffffff"; font.family: Theme.font; font.pixelSize: 14 }
                                Text { visible: st.live; width: parent.width; wrapMode: Text.WordWrap; text: "Live-режим: программы живут в памяти до перезагрузки. Установите Ssabitov на диск, чтобы они остались навсегда."; color: "#ffe08a"; font.family: Theme.font; font.pixelSize: 12 }
                            }
                        }
                        // категории
                        Flow {
                            visible: st.page === "home"
                            width: parent.width; spacing: 8
                            Repeater {
                                model: st.cats
                                Rectangle {
                                    required property string modelData
                                    readonly property bool cur: st.cat === modelData
                                    width: ct.width + 26; height: 32; radius: 16
                                    color: cur ? Theme.fg : (cm.containsMouse ? Theme.cardHi : Theme.card)
                                    Text { id: ct; anchors.centerIn: parent; text: modelData; color: cur ? (Theme.light ? "white" : "#12131a") : Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
                                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: st.cat = modelData }
                                }
                            }
                        }
                        Text { visible: st.page === "home"; text: st.cat === "Все" ? "Популярное" : st.cat; color: Theme.fg; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold }
                        Grid {
                            visible: st.page === "home"
                            width: parent.width
                            columns: Math.max(1, Math.floor((width + 12) / 300))
                            spacing: 12
                            Repeater {
                                model: st.page === "home" ? st.shownFeatured : []
                                AppCard { width: (pageCol.width - 12 * (parent.columns - 1)) / parent.columns; app: modelData; store: st }
                            }
                        }

                        // ===== ПОИСК =====
                        Text {
                            visible: st.page === "search"
                            text: st.query.trim() === "" ? "Введите название программы" : st.searching ? "Ищу «" + st.query.trim() + "»…" : "Найдено: " + st.found.length
                            color: Theme.fg; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold
                        }
                        Text {
                            visible: st.page === "search" && st.fp === "loading"
                            text: "Каталог Flathub загружается — результаты из него появятся через минуту"
                            color: Theme.orange; font.family: Theme.font; font.pixelSize: 12
                        }
                        Repeater {
                            model: st.page === "search" ? st.found : []
                            AppRow { width: pageCol.width; app: modelData; store: st }
                        }

                        // ===== УСТАНОВЛЕННЫЕ =====
                        Text { visible: st.page === "installed"; text: st.loadingInst ? "Загрузка…" : "Установленные программы: " + st.installedList.length; color: Theme.fg; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold }
                        Repeater {
                            model: st.page === "installed" ? st.installedList : []
                            AppRow { width: pageCol.width; app: modelData; store: st }
                        }

                        // ===== ОБНОВЛЕНИЯ =====
                        Row {
                            visible: st.page === "updates"
                            width: parent.width; spacing: 12
                            Text {
                                width: parent.width - upAll.width - 12; anchors.verticalCenter: parent.verticalCenter
                                text: st.live ? "Обновления — после установки на диск" : st.loadingUpd ? "Проверяю обновления…" : st.updatesList.length === 0 ? "Всё обновлено ✓" : "Доступно обновлений: " + st.updatesList.length
                                color: Theme.fg; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold; elide: Text.ElideRight
                            }
                            Btn { id: upAll; visible: !st.live && st.updatesList.length > 0; text: "Обновить всё"; primary: true; onClicked: st.act({ src: "system", id: "system", name: "Система" }, "upgrade") }
                        }
                        Repeater {
                            model: st.page === "updates" ? st.updatesList : []
                            Rectangle {
                                required property var modelData
                                width: pageCol.width; height: 48; radius: 12; color: Theme.card
                                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.id; color: Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width * 0.45; elide: Text.ElideRight }
                                Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: (modelData.from !== "" ? modelData.from + "  →  " : "") + modelData.to; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12 }
                            }
                        }
                    }
                }
            }

            // ---------- полоска текущей установки ----------
            Rectangle {
                id: jobBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: st.job ? 58 : 0
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                clip: true
                color: Theme.light ? "#ffffff" : "#1b1d29"
                Rectangle { width: parent.width; height: 1; color: Theme.sep }
                Column {
                    x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; spacing: 6
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: st.job ? (st.job.act === "remove" ? "Удаление: " : st.job.act === "upgrade" ? "" : "Установка: ") + st.job.name + " — " + st.jobText + (st.queue.length > 0 ? "  (в очереди ещё " + st.queue.length + ")" : "") : ""
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 13
                    }
                    Rectangle {
                        width: parent.width; height: 6; radius: 3; color: Theme.track
                        Rectangle { width: parent.width * st.jobP / 100; height: parent.height; radius: 3; color: Theme.accent; Behavior on width { NumberAnimation { duration: 300 } } }
                    }
                }
            }

            // ---------- окно пароля ----------
            Rectangle {
                anchors.fill: parent; color: "#80000000"
                visible: st.askFor !== null
                MouseArea { anchors.fill: parent }
                Rectangle {
                    anchors.centerIn: parent; width: 380; height: 238; radius: 20
                    color: Theme.light ? "#ffffff" : "#22243a"; border.color: Theme.stroke
                    Column {
                        x: 24; y: 22; width: parent.width - 48; spacing: 12
                        Text { text: "Нужен пароль"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 19; font.weight: Font.Bold }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: st.askFor ? (st.askFor.act === "remove" ? "Чтобы удалить «" + st.askFor.name + "», введите пароль от компьютера." : st.askFor.act === "upgrade" ? "Чтобы обновить систему, введите пароль от компьютера." : "Чтобы установить «" + st.askFor.name + "», введите пароль от компьютера.") : ""
                            color: Theme.dim; font.family: Theme.font; font.pixelSize: 13
                        }
                        Field { id: pwField; width: parent.width; password: true; placeholder: "Пароль"; onAccepted: okBtn.clicked() }
                        Text { visible: st.pwErr !== ""; text: st.pwErr; color: Theme.red; font.family: Theme.font; font.pixelSize: 12 }
                        Row {
                            anchors.right: parent.right; spacing: 10
                            Btn { text: "Отмена"; onClicked: { st.askFor = null; st.queue = []; st.pwErr = "" } }
                            Btn { id: okBtn; text: "OK"; primary: true; onClicked: { if (pwField.text === "") return; st.pw = pwField.text; pwField.text = ""; const j = st.askFor; st.askFor = null; st.begin(j) } }
                        }
                    }
                }
            }
        }
    }
}
