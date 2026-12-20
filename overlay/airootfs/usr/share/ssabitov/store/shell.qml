// =====================================================================
//  Ssabitov Store — программы в один клик (pacman + Flathub)
//  Поиск, подборка популярных программ, установленные, обновления.
//  Устанавливает ssabitov-pkg через sudo (пароль спрашивается один раз).
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick
import "catalog.js" as Catalog

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Ssabitov Store"
        w0: 1120; h0: 720
        minimumSize: Qt.size(560, 460)
        bgColor: Sk.bg
        overlayBar: true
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
            readonly property var cats: ["Все", "ИИ", "Браузеры", "Общение", "Интернет", "Игры", "Эмуляторы", "Мультимедиа", "Графика", "Офис", "Учёба", "Разработка", "Утилиты", "Windows"]
            readonly property var pkgIds: Catalog.apps.filter(a => a.src !== "web" && a.src !== "dl").map(a => a.id)
            // Windows-программы (.exe): установщики в Загрузках и уже установленные через Wine
            property var winFiles: []
            property var winApps: []
            property bool winLoading: false
            function loadWin() {
                winLoading = true
                App.query(["ssabitov-winapps", "files"], o => {
                    st.winFiles = o.map(l => l.split("\t")).filter(p => p.length >= 3).map(p => ({ path: p[0], name: p[0].replace(/^.*\//, ""), size: p[1], date: p[2] }))
                    App.query(["ssabitov-winapps", "installed"], o2 => {
                        st.winApps = o2.map(l => l.split("\t")).filter(p => p.length >= 2).map(p => ({ name: p[0], lnk: p[1] }))
                        st.winLoading = false
                    })
                })
            }
            property var missing: ({})            // "src:id" → true: программы нет в репозиториях — не показываем
            property bool showAll: false          // «Все»: сначала только популярное, по кнопке — весь каталог
            readonly property var featured: Catalog.apps.filter(a => !missing[a.src + ":" + a.id])
            readonly property var shownFeatured: cat !== "Все" ? featured.filter(a => a.cat === cat) : showAll ? featured : featured.filter(a => a.top)

            // данные из каталога (значок, цвет, категория) для результатов поиска и «Установленных»
            readonly property var byId: { const m = {}; for (const a of Catalog.apps) { m[a.src + ":" + a.id] = a; if (a.fh) for (const f of a.fh.split("|")) m["flatpak:" + f] = a } return m }
            function enrich(it) {
                const c = byId[it.src + ":" + it.id]
                if (c) { it.fh = c.fh; it.c = c.c; it.cat = c.cat; it.icon = c.icon; if (!it.desc) it.desc = c.desc }
                return it
            }
            function key(a) { return a.src + ":" + a.id }
            function isInst(a) { return !!inst[key(a)] }
            function busyWith(a) { return job && job.src === a.src && job.id === a.id }
            function queued(a) { return queue.some(q => q.src === a.src && q.id === a.id) }

            Component.onCompleted: {
                App.q("[ -d /run/archiso ] && echo live", o => st.live = o[0] === "live")
                // мгновенно — данные прошлого запуска, затем свежие
                App.q('cat "${XDG_CACHE_HOME:-$HOME/.cache}/ssabitov/store-overview.tsv" 2>/dev/null', o => { if (o.length > 0) st.applyOverview(o) })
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
                        App.query(["sudo", "-n", "/usr/local/bin/ssabitov-pkg", "setup"], (o2, c) => { st.fp = c === 0 ? "ready" : "error"; st.checkAvail(); if (st.query !== "") st.search() })
                    }
                })
            }
            // установлено ли / есть ли в репозиториях — один вызов вместо трёх, с кэшем
            function applyOverview(o) {
                const inst = Object.assign({}, st.inst), miss = {}
                for (const l of o) {
                    const p = l.split("\t")
                    if (p.length < 4) continue
                    inst[p[0] + ":" + p[1]] = p[2] === "1"
                    if (p[3] === "0") miss[p[0] + ":" + p[1]] = true
                }
                st.inst = inst; st.missing = miss
            }
            function checkAvail() { refreshState() }
            function refreshState() {
                App.query(["ssabitov-pkg", "overview"].concat(st.pkgIds), o => { if (o.length > 0) st.applyOverview(o) })
                App.query(["ssabitov-pkg", "dlstate"], o => {
                    const m = Object.assign({}, st.inst)
                    for (const l of o) { const p = l.split("\t"); if (p.length >= 3) m["dl:" + p[1]] = p[2] === "1" }
                    st.inst = m
                })
                App.query(["ssabitov-webapp", "list"], o => {
                    const m = Object.assign({}, st.inst)
                    for (const a of Catalog.apps) if (a.src === "web") m["web:" + a.id] = o.indexOf(a.id) >= 0
                    st.inst = m
                })
            }
            function search() {
                const q = query.trim()
                if (q === "") { page = "home"; return }
                page = "search"; searching = true
                App.query(["ssabitov-pkg", "search", q], o => {
                    if (q !== st.query.trim()) return
                    const r = [], m = Object.assign({}, st.inst), have = {}
                    // сначала — программы из каталога Store (в т.ч. веб-приложения: Claude, ChatGPT, Word…)
                    const ql0 = q.toLowerCase()
                    for (const a of st.featured)
                        if (a.name.toLowerCase().indexOf(ql0) >= 0 || (a.desc || "").toLowerCase().indexOf(ql0) >= 0 || a.id.toLowerCase().indexOf(ql0) >= 0) { r.push(a); have[a.src + ":" + a.id] = true }
                    for (const l of o) {
                        const p = l.split("\t")
                        if (p.length < 6) continue
                        if (have[p[0] + ":" + p[1]]) { m[p[0] + ":" + p[1]] = p[4] === "1"; continue }
                        const it = st.enrich({ src: p[0], id: p[1], name: p[2], ver: p[3], desc: p[5], icon: p[1] })
                        m[p[0] + ":" + p[1]] = p[4] === "1"
                        r.push(it)
                    }
                    // точные совпадения — выше
                    const ql = q.toLowerCase()
                    r.sort((a, b) => (b.name.toLowerCase() === ql) - (a.name.toLowerCase() === ql) || (b.name.toLowerCase().indexOf(ql) === 0) - (a.name.toLowerCase().indexOf(ql) === 0) || (!!b.cat) - (!!a.cat))
                    st.inst = m; st.found = r; st.searching = false
                })
            }
            function loadInstalled() {
                loadingInst = true
                App.query(["ssabitov-pkg", "installed"], o => {
                    const r = [], m = Object.assign({}, st.inst)
                    for (const l of o) { const p = l.split("\t"); if (p.length >= 6) { r.push(st.enrich({ src: p[0], id: p[1], name: p[2], ver: p[3], desc: p[5], icon: p[1] })); m[p[0] + ":" + p[1]] = true } }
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
                if (a.src === "web") {
                    // веб-приложение: просто ярлык в Launchpad, пароль и загрузка не нужны
                    App.query(what === "install" ? ["ssabitov-webapp", "install", a.id, a.name, a.url] : ["ssabitov-webapp", "remove", a.id], (o, c) => {
                        const m = Object.assign({}, st.inst); m["web:" + a.id] = what === "install" && c === 0; st.inst = m
                        App.run(["ssabitov-shell", "appsChanged"])
                        if (c === 0 && what === "install") App.run(["notify-send", "-a", "Ssabitov Store", "-i", "/usr/share/ssabitov/store/web/" + a.id + ".svg", a.name + " добавлено", "Открывается отдельным окном — найдите в Launchpad или в поиске (Win+Пробел)"])
                    })
                    return
                }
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
                if (a.src === "web") { App.run(["ssabitov-webapp", "open", a.url, a.id]); return }
                if (a.src === "dl") { if (a.run) App.run(a.run); else if (a.fp) App.run(["flatpak", "run", a.fp]); else App.q('gio launch "/usr/local/share/applications/ssabitov-dl-' + a.id.replace(/[^a-z0-9_-]/g, "") + '.desktop"', () => {}); return }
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
                        // браузеры (Chrome и др.): сразу включить им системную рамку с рабочими кнопками окна
                        if (j.act === "install") App.run(["ssabitov-appfix"])
                        if (j.act === "install" && j.src === "pacman") st.checkAvail()
                        // программа сразу появляется в Launchpad (сетке приложений)
                        App.run(["ssabitov-shell", "appsChanged"])
                        if (st.page === "installed") st.loadInstalled()
                        if (j.act === "upgrade") st.loadUpdates()
                    } else {
                        App.run(["notify-send", "-a", "Ssabitov Store", "-i", "dialog-error", "Не получилось: " + j.name, runner.errText || "Проверьте подключение к интернету"])
                    }
                    st.next()
                }
            }

            // ================= ВИД =================
            // фон: чёрный с красным свечением
            Rectangle { anchors.fill: parent; color: Sk.bg }
            Rectangle {
                width: parent.width * 0.9; height: width * 0.7; radius: width / 2
                x: parent.width * 0.45; y: -height * 0.55; opacity: 0.55
                gradient: Gradient {
                    GradientStop { position: 0; color: "#3a0a10" }
                    GradientStop { position: 1; color: "transparent" }
                }
            }

            // ---------- левая колонка ----------
            Rectangle {
                id: sideBg
                width: side.width + 28; height: parent.height
                color: Sk.panel
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Sk.line }
            }
            Column {
                id: side
                x: 14; y: 46; width: st.narrow ? 52 : 214; spacing: 6
                // логотип
                Row {
                    spacing: 12; height: 58
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        source: "file:///usr/share/ssabitov/apps/ssabitov-store.svg"
                        width: st.narrow ? 52 : 46; height: width; sourceSize: Qt.size(96, 96); smooth: true; mipmap: true
                    }
                    Column {
                        visible: !st.narrow
                        anchors.verticalCenter: parent.verticalCenter; spacing: 1
                        Text { text: "SSABITOV"; color: Sk.text; font.family: Sk.display; font.pixelSize: 15; font.weight: Font.Bold; font.letterSpacing: 1.5 }
                        Text { text: "STORE"; color: Sk.red; font.family: Sk.display; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 4 }
                    }
                }
                Item { width: 1; height: 10 }
                Item {
                    width: side.width; height: navCol.height
                    // красная «таблетка» переезжает к выбранному пункту
                    Rectangle {
                        id: navInd
                        readonly property int idx: ["home", "search", "installed", "updates", "windows"].indexOf(st.page)
                        width: parent.width; height: 46; radius: 15
                        y: idx * 52
                        Behavior on y { NumberAnimation { duration: Sk.mid; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Sk.red } GradientStop { position: 1; color: Sk.red2 } }
                        Rectangle { anchors.fill: parent; anchors.margins: -4; radius: parent.radius + 4; color: "transparent"; border.width: 4; border.color: "#24ff2d3a" }
                    }
                    Column {
                        id: navCol
                        width: parent.width; spacing: 6
                        Repeater {
                            model: [
                                { p: "home", t: "Главная", g: "home_outline" },
                                { p: "search", t: "Поиск", g: "magnify" },
                                { p: "installed", t: "Мои программы", g: "application_outline" },
                                { p: "updates", t: "Обновления", g: "refresh" },
                                { p: "windows", t: "Windows (.exe)", g: "microsoft_windows" }
                            ]
                            Item {
                                required property var modelData
                                readonly property bool cur: st.page === modelData.p
                                width: side.width; height: 46
                                Rectangle { anchors.fill: parent; radius: 15; color: !parent.cur && nm.containsMouse ? "#17171c" : "transparent"; Behavior on color { ColorAnimation { duration: Sk.fast } } }
                                Text {
                                    x: st.narrow ? (parent.width - width) / 2 : 16; anchors.verticalCenter: parent.verticalCenter
                                    text: Ic.c(modelData.g); font.family: Ic.family; font.pixelSize: 20
                                    color: parent.cur ? "white" : Sk.dim
                                    Behavior on color { ColorAnimation { duration: Sk.fast } }
                                }
                                Text {
                                    visible: !st.narrow; x: 50; anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.t; color: parent.cur ? "white" : Sk.text
                                    font.family: Sk.body; font.pixelSize: 14; font.weight: parent.cur ? Font.ExtraBold : Font.DemiBold
                                }
                                Rectangle {
                                    visible: modelData.p === "updates" && st.updatesList.length > 0
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(22, uc.width + 12); height: 22; radius: 11; color: parent.cur ? "white" : Sk.red
                                    Text { id: uc; anchors.centerIn: parent; text: st.updatesList.length; color: parent.parent.cur ? Sk.red : "white"; font.family: Sk.body; font.pixelSize: 11; font.weight: Font.ExtraBold }
                                }
                                MouseArea {
                                    id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        st.page = modelData.p
                                        if (modelData.p === "search") input.forceActiveFocus()
                                        if (modelData.p === "installed") st.loadInstalled()
                                        if (modelData.p === "updates") st.loadUpdates()
                                        if (modelData.p === "windows") st.loadWin()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // источники
            Column {
                visible: !st.narrow
                x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 18 + jobBar.height; width: side.width - 8; spacing: 6
                Text { text: "ИСТОЧНИКИ"; color: Sk.faint; font.family: Sk.display; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.6 }
                Row {
                    spacing: 8
                    Rectangle { width: 7; height: 7; radius: 4; color: Sk.ok; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Arch Linux"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 12; font.weight: Font.DemiBold }
                }
                Row {
                    spacing: 8
                    Rectangle {
                        width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter
                        color: st.fp === "ready" ? Sk.ok : st.fp === "loading" ? "#ffb020" : Sk.red
                        SequentialAnimation on opacity { running: st.fp === "loading"; loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                    }
                    Text {
                        text: "Flathub" + (st.fp === "ready" ? "" : st.fp === "loading" ? " · загрузка…" : st.fp === "none" ? " · нет Flatpak" : st.fp === "error" ? " · нет интернета" : "")
                        color: Sk.dim; font.family: Sk.body; font.pixelSize: 12; font.weight: Font.DemiBold
                    }
                }
            }

            // ---------- основная часть ----------
            Item {
                id: main
                anchors { left: sideBg.right; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 44; bottom: jobBar.top }

                // поиск
                Rectangle {
                    id: sbox
                    width: parent.width; height: 48; radius: 24
                    color: input.activeFocus ? "#141418" : "#111115"
                    border.color: input.activeFocus ? Sk.red : Sk.line; border.width: input.activeFocus ? 1.5 : 1
                    Behavior on border.color { ColorAnimation { duration: Sk.fast } }
                    Rectangle { visible: input.activeFocus; anchors.fill: parent; anchors.margins: -4; radius: parent.radius + 4; color: "transparent"; border.width: 4; border.color: "#1fff2d3a" }
                    Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: Ic.c("magnify"); font.family: Ic.family; font.pixelSize: 20; color: input.activeFocus ? Sk.red : Sk.faint }
                    TextInput {
                        id: input
                        x: 50; width: parent.width - 70; anchors.verticalCenter: parent.verticalCenter
                        color: Sk.text; font.family: Sk.body; font.pixelSize: 15; font.weight: Font.DemiBold; clip: true; selectionColor: Sk.red
                        onTextChanged: { st.query = text; searchT.restart() }
                        Keys.onReturnPressed: { searchT.stop(); st.search() }
                        Keys.onEscapePressed: text = ""
                    }
                    Text { x: 50; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: "Найти программу: Telegram, Steam, Chrome, OBS…"; color: Sk.faint; font.family: Sk.body; font.pixelSize: 15 }
                    Timer { id: searchT; interval: 400; onTriggered: st.search() }
                }

                // ===== ГЛАВНАЯ: сетка программ. GridView создаёт карточки только для видимой части
                // экрана — поэтому каталог из сотен программ открывается так же быстро, как из десяти.
                GridView {
                    id: homeGrid
                    visible: st.page === "home"
                    anchors { top: sbox.bottom; topMargin: 18; left: parent.left; right: parent.right; bottom: parent.bottom }
                    readonly property int cols: Math.max(1, Math.floor((width + 14) / 290))
                    cellWidth: width / cols; cellHeight: 198
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    flickDeceleration: 2600; maximumFlickVelocity: 4200
                    cacheBuffer: 400
                    reuseItems: true
                    // шапка (витрина и категории) создаётся чуть позже карточек — держим вид в самом верху,
                    // пока пользователь сам не начал прокручивать
                    property bool touched: false
                    onMovementStarted: touched = true
                    onModelChanged: touched = false
                    onOriginYChanged: if (!touched) contentY = originY
                    onContentHeightChanged: if (!touched) contentY = originY
                    model: st.page === "home" ? st.shownFeatured : []
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: homeGrid.cellWidth; height: homeGrid.cellHeight
                        AppCard {
                            x: (index % homeGrid.cols) * 14 / homeGrid.cols
                            width: (homeGrid.width - 14 * (homeGrid.cols - 1)) / homeGrid.cols
                            app: modelData; store: st; order: index
                        }
                    }
                    header: Column {
                        width: homeGrid.width; spacing: 16; bottomPadding: 16
                // ===== ГЛАВНАЯ: витрина =====
                Rectangle {
                    width: parent.width; height: 196; radius: 26
                    clip: true
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#16070a" }
                        GradientStop { position: 0.6; color: "#2a070d" }
                        GradientStop { position: 1; color: "#4a0a12" }
                    }
                    border.color: "#3a1218"
                    // свечение
                    Rectangle {
                        width: 380; height: 380; radius: 190; x: parent.width - 300; y: -110
                        gradient: Gradient { GradientStop { position: 0; color: "#66ff2d3a" } GradientStop { position: 1; color: "transparent" } }
                    }
                    // луч, как на значке Store, медленно «пробегает» по витрине
                    Rectangle {
                        id: beam
                        width: parent.width * 1.5; height: 2; rotation: -14
                        x: -parent.width * 0.25; y: parent.height * 0.72
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 0.5; color: "#ff3a46" }
                            GradientStop { position: 1; color: "transparent" } }
                        SequentialAnimation on opacity { running: !Sk.lite && st.page === "home"; loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 1800; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine } }
                    }
                    Image {
                        visible: !st.narrow
                        anchors.right: parent.right; anchors.rightMargin: 34; anchors.verticalCenter: parent.verticalCenter
                        source: "file:///usr/share/ssabitov/apps/ssabitov-store.svg"
                        width: 150; height: 150; sourceSize: Qt.size(300, 300); smooth: true; mipmap: true
                        rotation: 8
                        SequentialAnimation on y { running: !Sk.lite && st.page === "home"; loops: Animation.Infinite
                            NumberAnimation { from: 22; to: 14; duration: 2200; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 14; to: 22; duration: 2200; easing.type: Easing.InOutSine } }
                    }
                    Column {
                        x: 30; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        width: parent.width - (st.narrow ? 60 : 250)
                        Text { text: "ВСЁ ЛУЧШЕЕ —\nВ ОДИН КЛИК"; color: "white"; font.family: Sk.display; font.pixelSize: st.narrow ? 22 : 28; font.weight: Font.Black; lineHeight: 1.05 }
                        Text { width: parent.width; wrapMode: Text.WordWrap; text: st.featured.length + " программ: Arch Linux, Flathub, нейросети и веб-приложения. Без терминала, без вирусов, с обновлениями."; color: "#d9ffffff"; font.family: Sk.body; font.pixelSize: 14; font.weight: Font.Medium }
                        Text { visible: st.live; width: parent.width; wrapMode: Text.WordWrap; text: "Live-режим: программы живут в памяти до перезагрузки. Установите Ssabitov на диск, чтобы они остались."; color: "#ffb4b9"; font.family: Sk.body; font.pixelSize: 12; font.weight: Font.DemiBold }
                    }
                }
                // категории
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: st.cats
                        Rectangle {
                            required property string modelData
                            readonly property bool cur: st.cat === modelData
                            width: ct.width + 30; height: 36; radius: 18
                            color: cur ? Sk.red : (cm.containsMouse ? "#1c1c22" : Sk.card)
                            border.color: cur ? "transparent" : (cm.containsMouse ? Sk.lineHot : Sk.line)
                            Behavior on color { ColorAnimation { duration: Sk.fast } }
                            scale: cm.pressed ? 0.95 : 1
                            Behavior on scale { NumberAnimation { duration: Sk.fast } }
                            Text { id: ct; anchors.centerIn: parent; text: modelData; color: parent.cur ? "white" : Sk.text; font.family: Sk.body; font.pixelSize: 13; font.weight: Font.Bold }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { st.cat = modelData; homeGrid.touched = false; homeGrid.contentY = homeGrid.originY } }
                        }
                    }
                }
                Row {
                    spacing: 12
                    Rectangle { width: 4; height: 24; radius: 2; color: Sk.red; anchors.verticalCenter: parent.verticalCenter }
                    Text { id: secT; text: (st.cat === "Все" ? (st.showAll ? "Все программы" : "Популярное") : st.cat).toUpperCase(); color: Sk.text; font.family: Sk.display; font.pixelSize: 18; font.weight: Font.Bold; font.letterSpacing: 0.5 }
                    Text { anchors.baseline: secT.baseline; text: st.shownFeatured.length; color: Sk.red; font.family: Sk.display; font.pixelSize: 14; font.weight: Font.Bold }
                }
                    }
                    footer: Item {
                        width: homeGrid.width; height: st.cat === "Все" ? 84 : 20
                        SButton {
                            visible: st.cat === "Все"
                            anchors.centerIn: parent
                            kind: st.showAll ? "ghost" : "primary"; h: 44
                            icon: st.showAll ? "chevron_up" : "view_grid_outline"
                            text: st.showAll ? "Только популярное" : "Показать все программы · " + st.featured.length
                            onClicked: { st.showAll = !st.showAll; if (!st.showAll) homeGrid.positionViewAtBeginning() }
                        }
                    }
                }

                Flickable {
                    id: fl
                    visible: st.page !== "home"
                    anchors { top: sbox.bottom; topMargin: 18; left: parent.left; right: parent.right; bottom: parent.bottom }
                    contentHeight: pageCol.height + 24
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    flickDeceleration: 2600; maximumFlickVelocity: 4200
                    Column {
                        id: pageCol
                        width: fl.width; spacing: 16
                        // смена страниц — мягкое появление
                        opacity: 1
                        Connections { target: st; function onPageChanged() { pageFade.restart(); fl.contentY = 0; homeGrid.touched = false; homeGrid.touched = false; homeGrid.contentY = homeGrid.originY } }
                        NumberAnimation { id: pageFade; target: pageCol; property: "opacity"; from: 0.25; to: 1; duration: Sk.mid; easing.type: Easing.OutCubic }

                        // ===== ПОИСК =====
                        Text {
                            visible: st.page === "search"
                            text: st.query.trim() === "" ? "ЧТО ИЩЕМ?" : st.searching ? "ИЩУ «" + st.query.trim().toUpperCase() + "»…" : "НАЙДЕНО: " + st.found.length
                            color: Sk.text; font.family: Sk.display; font.pixelSize: 18; font.weight: Font.Bold
                        }
                        Text {
                            visible: st.page === "search" && st.query.trim() === ""
                            text: "Введите название программы в строку поиска сверху"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13
                        }
                        Text {
                            visible: st.page === "search" && st.fp === "loading"
                            text: "Каталог Flathub загружается — результаты из него появятся через минуту"
                            color: "#ffb020"; font.family: Sk.body; font.pixelSize: 12; font.weight: Font.DemiBold
                        }
                        // крутилка во время поиска
                        Item {
                            visible: st.page === "search" && st.searching
                            width: parent.width; height: 60
                            Rectangle {
                                anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: "transparent"
                                border.width: 3; border.color: "#2a2a32"
                                Rectangle { width: 10; height: 10; radius: 5; color: Sk.red; x: parent.width / 2 - 5; y: -3 }
                                RotationAnimation on rotation { running: st.page === "search" && st.searching; from: 0; to: 360; duration: 800; loops: Animation.Infinite }
                            }
                        }
                        Repeater {
                            model: st.page === "search" ? st.found : []
                            AppRow { width: pageCol.width; app: modelData; store: st }
                        }

                        // ===== МОИ ПРОГРАММЫ =====
                        Text { visible: st.page === "installed"; text: st.loadingInst ? "ЗАГРУЗКА…" : "МОИ ПРОГРАММЫ · " + st.installedList.length; color: Sk.text; font.family: Sk.display; font.pixelSize: 18; font.weight: Font.Bold }
                        Text { visible: st.page === "installed" && !st.loadingInst && st.installedList.length === 0; text: "Здесь появятся программы, которые вы установите из Store"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13 }
                        Repeater {
                            model: st.page === "installed" ? st.installedList : []
                            AppRow { width: pageCol.width; app: modelData; store: st }
                        }

                        // ===== WINDOWS (.exe) =====
                        Rectangle {
                            visible: st.page === "windows"
                            width: parent.width; height: winInfo.height + 40; radius: 24
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#101a2a" } GradientStop { position: 1; color: "#1a0d14" } }
                            border.color: Sk.line
                            Column {
                                id: winInfo
                                x: 24; y: 20; width: parent.width - 48; spacing: 8
                                Text { text: "ПРОГРАММЫ ДЛЯ WINDOWS"; color: "white"; font.family: Sk.display; font.pixelSize: 20; font.weight: Font.Black }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: "Скачайте установщик .exe или .msi в браузере — он появится ниже. Нажмите «Установить»: программа поставится через Wine в защищённой песочнице, а потом её можно добавить в Launchpad. Также .exe открываются двойным щелчком в «Файлах». Игры для Windows лучше ставить через Steam, Heroic или Bottles."
                                    color: "#c8c8d0"; font.family: Sk.body; font.pixelSize: 13; lineHeight: 1.1
                                }
                            }
                        }
                        Row {
                            visible: st.page === "windows"; spacing: 12
                            Rectangle { width: 4; height: 22; radius: 2; color: Sk.red; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "УСТАНОВЩИКИ В ЗАГРУЗКАХ · " + st.winFiles.length; color: Sk.text; font.family: Sk.display; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        Text { visible: st.page === "windows" && !st.winLoading && st.winFiles.length === 0; text: "Файлов .exe и .msi пока нет в «Загрузках» и на «Рабочем столе»"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13 }
                        Repeater {
                            model: st.page === "windows" ? st.winFiles : []
                            Rectangle {
                                required property var modelData
                                width: pageCol.width; height: 64; radius: 18; color: Sk.card; border.color: Sk.line
                                Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 12; color: "#14ffffff"
                                    Text { anchors.centerIn: parent; text: Ic.c("microsoft_windows"); font.family: Ic.family; font.pixelSize: 20; color: "#5aa0ff" } }
                                Column {
                                    x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 66 - 160; spacing: 2
                                    Text { width: parent.width; elide: Text.ElideMiddle; text: modelData.name; color: Sk.text; font.family: Sk.body; font.pixelSize: 14; font.weight: Font.ExtraBold }
                                    Text { text: modelData.size + " МБ · " + modelData.date; color: Sk.faint; font.family: Sk.body; font.pixelSize: 11 }
                                }
                                SButton { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; h: 34; icon: "download_outline"; text: "Установить"
                                    onClicked: { App.run(["ssabitov-wine", modelData.path]); winRefresh.restart() } }
                            }
                        }
                        Row {
                            visible: st.page === "windows"; spacing: 12
                            Rectangle { width: 4; height: 22; radius: 2; color: Sk.red; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "УСТАНОВЛЕННЫЕ · " + st.winApps.length; color: Sk.text; font.family: Sk.display; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        Text { visible: st.page === "windows" && !st.winLoading && st.winApps.length === 0; text: "Здесь появятся Windows-программы после установки"; color: Sk.dim; font.family: Sk.body; font.pixelSize: 13 }
                        Repeater {
                            model: st.page === "windows" ? st.winApps : []
                            Rectangle {
                                required property var modelData
                                width: pageCol.width; height: 64; radius: 18; color: Sk.card; border.color: Sk.line
                                Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 12; color: "#14ffffff"
                                    Image { anchors.centerIn: parent; source: "file:///usr/share/ssabitov/apps/wine.svg"; width: 28; height: 28; sourceSize: Qt.size(56, 56) } }
                                Text { x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 66 - 270; elide: Text.ElideRight; text: modelData.name; color: Sk.text; font.family: Sk.body; font.pixelSize: 14; font.weight: Font.ExtraBold }
                                Row {
                                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    SButton { kind: "ghost"; h: 34; icon: "pin_outline"; text: "В Launchpad"
                                        onClicked: App.query(["ssabitov-winapps", "pin", modelData.lnk, modelData.name], (o, c) => { if (c === 0) { App.run(["ssabitov-shell", "appsChanged"]); App.run(["notify-send", "-a", "Ssabitov Store", modelData.name + " — в Launchpad", ""]) } }) }
                                    SButton { h: 34; icon: "play"; text: "Запустить"; onClicked: App.run(["ssabitov-wine", modelData.lnk]) }
                                }
                            }
                        }
                        Timer { id: winRefresh; interval: 15000; repeat: true; running: st.page === "windows"; onTriggered: st.loadWin() }
                        Row {
                            visible: st.page === "windows"; spacing: 12
                            Rectangle { width: 4; height: 22; radius: 2; color: Sk.red; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "ПОМОЩНИКИ ДЛЯ WINDOWS-ПРОГРАММ"; color: Sk.text; font.family: Sk.display; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        Grid {
                            id: winGrid
                            visible: st.page === "windows"
                            width: parent.width; columns: Math.max(1, Math.floor((width + 14) / 290)); spacing: 14
                            Repeater {
                                model: st.page === "windows" ? st.featured.filter(a => a.cat === "Windows" || a.id === "net.davidotek.pupgui2" || a.id === "com.heroicgameslauncher.hgl" || a.id === "lutris") : []
                                AppCard { required property var modelData; required property int index
                                    width: (pageCol.width - 14 * (winGrid.columns - 1)) / winGrid.columns; app: modelData; store: st; order: index }
                            }
                        }

                        // ===== ОБНОВЛЕНИЯ =====
                        Item {
                            visible: st.page === "updates"
                            width: parent.width; height: 48
                            Text {
                                width: parent.width - upAll.width - 12; anchors.verticalCenter: parent.verticalCenter
                                text: st.live ? "ОБНОВЛЕНИЯ — ПОСЛЕ УСТАНОВКИ НА ДИСК" : st.loadingUpd ? "ПРОВЕРЯЮ ОБНОВЛЕНИЯ…" : st.updatesList.length === 0 ? "ВСЁ ОБНОВЛЕНО ✓" : "ДОСТУПНО ОБНОВЛЕНИЙ: " + st.updatesList.length
                                color: Sk.text; font.family: Sk.display; font.pixelSize: 18; font.weight: Font.Bold; elide: Text.ElideRight
                            }
                            SButton { id: upAll; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: !st.live && st.updatesList.length > 0; h: 42; icon: "refresh"; text: "Обновить всё"; onClicked: st.act({ src: "system", id: "system", name: "Система" }, "upgrade") }
                        }
                        Repeater {
                            model: st.page === "updates" ? st.updatesList : []
                            Rectangle {
                                required property var modelData
                                width: pageCol.width; height: 54; radius: 16; color: Sk.card; border.color: Sk.line
                                Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: modelData.id; color: Sk.text; font.family: Sk.body; font.pixelSize: 14; font.weight: Font.Bold; width: parent.width * 0.45; elide: Text.ElideRight }
                                Text { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: (modelData.from !== "" ? modelData.from + "  →  " : "") + modelData.to; color: Sk.dim; font.family: Theme.mono; font.pixelSize: 12 }
                            }
                        }
                    }
                }
            }

            // ---------- полоска текущей установки ----------
            Rectangle {
                id: jobBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: st.job ? 66 : 0
                Behavior on height { NumberAnimation { duration: Sk.mid; easing.type: Easing.OutCubic } }
                clip: true
                color: "#0e0e11"
                Rectangle { width: parent.width; height: 1; color: Sk.lineHot }
                StoreIcon { id: jobIc; x: 20; anchors.verticalCenter: parent.verticalCenter; size: 36; app: st.job ? st.enrich({ src: st.job.src, id: st.job.id, name: st.job.name }) : ({}) }
                Column {
                    anchors { left: jobIc.right; leftMargin: 14; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Row {
                        width: parent.width; spacing: 10
                        Text {
                            width: parent.width - pc.width - 10; elide: Text.ElideRight
                            text: st.job ? (st.job.act === "remove" ? "Удаление: " : st.job.act === "upgrade" ? "" : "Установка: ") + st.job.name + " — " + st.jobText + (st.queue.length > 0 ? "  · в очереди ещё " + st.queue.length : "") : ""
                            color: Sk.text; font.family: Sk.body; font.pixelSize: 13; font.weight: Font.Bold
                        }
                        Text { id: pc; text: st.jobP + "%"; color: Sk.red; font.family: Sk.display; font.pixelSize: 13; font.weight: Font.Bold }
                    }
                    Rectangle {
                        width: parent.width; height: 6; radius: 3; color: "#202027"; clip: true
                        Rectangle {
                            width: parent.width * st.jobP / 100; height: parent.height; radius: 3
                            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Sk.red2 } GradientStop { position: 1; color: "#ff5a64" } }
                            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                        }
                        Rectangle {
                            width: 80; height: parent.height
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#00ffffff" } GradientStop { position: 0.5; color: "#55ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
                            NumberAnimation on x { running: !!st.job; from: -80; to: jobBar.width; duration: 1400; loops: Animation.Infinite }
                        }
                    }
                }
            }

            // ---------- окно пароля ----------
            Rectangle {
                id: pwDlg
                anchors.fill: parent; color: "#b0000000"
                visible: opacity > 0
                opacity: st.askFor !== null ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Sk.fast } }
                MouseArea { anchors.fill: parent }
                Rectangle {
                    anchors.centerIn: parent; width: 400; height: dlgCol.height + 52; radius: 26
                    color: "#121216"; border.color: Sk.lineHot
                    scale: st.askFor !== null ? 1 : 0.92
                    Behavior on scale { NumberAnimation { duration: Sk.mid; easing.type: Easing.OutBack } }
                    Rectangle {
                        width: parent.width; height: 120; radius: parent.radius
                        gradient: Gradient { GradientStop { position: 0; color: "#2a0b10" } GradientStop { position: 1; color: "transparent" } }
                    }
                    Column {
                        id: dlgCol
                        x: 26; y: 26; width: parent.width - 52; spacing: 14
                        Rectangle {
                            width: 52; height: 52; radius: 16
                            gradient: Gradient { GradientStop { position: 0; color: Sk.red } GradientStop { position: 1; color: Sk.red2 } }
                            Text { anchors.centerIn: parent; text: Ic.c("lock_outline"); font.family: Ic.family; font.pixelSize: 26; color: "white" }
                        }
                        Text { text: "НУЖЕН ПАРОЛЬ"; color: Sk.text; font.family: Sk.display; font.pixelSize: 18; font.weight: Font.Bold }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: st.askFor ? (st.askFor.act === "remove" ? "Чтобы удалить «" + st.askFor.name + "», введите пароль от компьютера." : st.askFor.act === "upgrade" ? "Чтобы обновить систему, введите пароль от компьютера." : "Чтобы установить «" + st.askFor.name + "», введите пароль от компьютера.") : ""
                            color: Sk.dim; font.family: Sk.body; font.pixelSize: 13; font.weight: Font.Medium
                        }
                        Rectangle {
                            width: parent.width; height: 46; radius: 23
                            color: "#0c0c0f"; border.color: pwField.activeFocus ? Sk.red : Sk.line; border.width: pwField.activeFocus ? 1.5 : 1
                            TextInput {
                                id: pwField
                                x: 18; width: parent.width - 36; anchors.verticalCenter: parent.verticalCenter
                                echoMode: TextInput.Password; passwordCharacter: "●"
                                color: Sk.text; font.family: Sk.body; font.pixelSize: 15; selectionColor: Sk.red; clip: true
                                onAccepted: okBtn.clicked()
                                Keys.onEscapePressed: cancelBtn.clicked()
                            }
                            Text { x: 18; anchors.verticalCenter: parent.verticalCenter; visible: pwField.text === ""; text: "Пароль"; color: Sk.faint; font.family: Sk.body; font.pixelSize: 15 }
                        }
                        Text { visible: st.pwErr !== ""; text: st.pwErr; color: "#ff6b75"; font.family: Sk.body; font.pixelSize: 12; font.weight: Font.Bold }
                        Row {
                            anchors.right: parent.right; spacing: 10
                            SButton { id: cancelBtn; kind: "ghost"; h: 40; text: "Отмена"; onClicked: { st.askFor = null; st.queue = []; st.pwErr = "" } }
                            SButton { id: okBtn; h: 40; text: "Продолжить"; onClicked: { if (pwField.text === "") return; st.pw = pwField.text; pwField.text = ""; const j = st.askFor; st.askFor = null; st.begin(j) } }
                        }
                    }
                }
            }
        }
    }
}
