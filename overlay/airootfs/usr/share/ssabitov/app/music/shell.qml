// =====================================================================
//  Ssabitov — «Музыка»
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic
import QtMultimedia

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Музыка"
        w0: 1060; h0: 680
        bgColor: Theme.light ? "#f4eaf6" : "#120a1c"
        cornerRad: 28

        Item {
            id: root
            anchors.fill: parent
            focus: true
            Rectangle { z: -1; anchors.fill: parent; visible: !Theme.light   // студийная подсветка
                gradient: Gradient { orientation: Gradient.Vertical
                    GradientStop { position: 0; color: "#2a0f46" } GradientStop { position: 0.55; color: "#150a24" } GradientStop { position: 1; color: "#0b0612" } } }
            Rectangle { z: -1; visible: !Theme.light; x: -140; y: -160; width: 520; height: 520; radius: 260; color: "#33ff2d95"; opacity: 0.35 }
            readonly property var exts: ["mp3", "flac", "ogg", "opus", "m4a", "aac", "wav", "wma", "alac", "ape"]
            readonly property string coverDir: App.dataDir + "/covers"
            function url(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
            function hash(s) { let h = 5381; for (let i = 0; i < s.length; i++) h = ((h << 5) + h + s.charCodeAt(i)) | 0; return (h >>> 0).toString(16) }
            function tm(sec) { sec = Math.floor(sec || 0); return Math.floor(sec / 60) + ":" + App.pad(sec % 60) }

            // ---------- медиатека ----------
            property var cache: ({})        // путь → {t, a, al, d, m, c}
            property var tracks: []
            property var favs: ({})
            property bool scanning: false
            property string view: "songs"   // songs | albums | artists | favs | album:<name> | artist:<name>
            Component.onCompleted: {
                App.load("library.json", {}, c => { root.cache = c; root.rebuild(); root.scan() })
                App.load("favs.json", {}, f => root.favs = f)
                App.load("player.json", {}, s => { if (s.vol !== undefined) aout.volume = s.vol; if (s.shuffle) root.shuffle = s.shuffle; if (s.rep) root.rep = s.rep })
            }
            function rebuild() {
                const l = Object.keys(cache).map(p => Object.assign({ path: p }, cache[p]))
                l.sort((a, b) => (a.a || "").localeCompare(b.a || "") || (a.al || "").localeCompare(b.al || "") || (a.n || 0) - (b.n || 0) || a.t.localeCompare(b.t))
                tracks = l
            }
            function scan() {
                scanning = true
                const dirs = [App.home + "/Music", App.home + "/Downloads", App.home + "/Desktop"]
                const argDir = App.arg !== "" ? App.arg.substring(0, App.arg.lastIndexOf("/")) : ""
                if (argDir && dirs.indexOf(argDir) === -1) dirs.push(argDir)
                App.qa('for d in "$@"; do [ -d "$d" ] && find "$d" -maxdepth 6 -type f \\( ' + exts.map(e => '-iname "*.' + e + '"').join(" -o ") + ' \\) -printf "%T@\\t%p\\n"; done 2>/dev/null', dirs, out => {
                    const found = {}, need = []
                    for (const l of out) { const i = l.indexOf("\t"); const m = Math.floor(+l.substring(0, i)), p = l.substring(i + 1); found[p] = m; if (!cache[p] || cache[p].m !== m) need.push(p) }
                    const c = {}; for (const p in found) if (cache[p]) c[p] = cache[p]
                    cache = c
                    if (need.length === 0) { rebuild(); scanning = false; App.save("library.json", cache); afterScan(); return }
                    probe(need, found)
                })
            }
            // теги через ffprobe, пачками
            function probe(list, found) {
                const batch = list.slice(0, 40), rest = list.slice(40)
                App.qa('mkdir -p "$1"; cd "$1"; shift; for f; do printf "@@%s\\n" "$f"; ffprobe -v quiet -show_entries format=duration:format_tags=title,artist,album,track,album_artist -of default=nw=1 -- "$f"; done', [coverDir].concat(batch), out => {
                    let cur = null; const c = Object.assign({}, cache)
                    for (const l of out) {
                        if (l.indexOf("@@") === 0) { cur = l.substring(2); const n = cur.substring(cur.lastIndexOf("/") + 1).replace(/\.[^.]+$/, ""); c[cur] = { t: n, a: "", al: "", d: 0, n: 0, m: found[cur] || 0 }; continue }
                        if (!cur) continue
                        const k = l.substring(0, l.indexOf("=")).toLowerCase(), v = l.substring(l.indexOf("=") + 1).trim()
                        if (k === "duration") c[cur].d = +v || 0
                        else if (k === "tag:title" && v) c[cur].t = v
                        else if (k === "tag:artist" && v) c[cur].a = v
                        else if (k === "tag:album_artist" && v && !c[cur].a) c[cur].a = v
                        else if (k === "tag:album" && v) c[cur].al = v
                        else if (k === "tag:track") c[cur].n = parseInt(v) || 0
                    }
                    cache = c; rebuild()
                    if (rest.length) probe(rest, found); else { scanning = false; App.save("library.json", cache); afterScan() }
                })
            }
            function afterScan() {
                if (App.arg !== "" && !started) { started = true; const i = tracks.findIndex(t => t.path === App.arg); if (i >= 0) playList(tracks, i) }
                // обложки альбомов
                const albums = {}; for (const t of tracks) { const k = coverKey(t); if (!albums[k]) albums[k] = t.path }
                const args = []; for (const k in albums) { args.push(k); args.push(albums[k]) }
                if (args.length) App.qa('d="$1"; shift; mkdir -p "$d"; while [ $# -ge 2 ]; do [ -e "$d/$1.jpg" ] || [ -e "$d/$1.none" ] || ffmpeg -v quiet -y -i "$2" -an -c:v mjpeg -vf scale=400:-1 -frames:v 1 "$d/$1.jpg" 2>/dev/null || : > "$d/$1.none"; shift 2; done; ls "$d"', [coverDir].concat(args), out => { const s = {}; for (const f of out) if (f.endsWith(".jpg")) s[f.slice(0, -4)] = true; root.covers = s })
            }
            property bool started: false
            property var covers: ({})
            function coverKey(t) { return hash((t.al || t.path.substring(0, t.path.lastIndexOf("/"))) + "|" + (t.al ? t.a : "")) }
            function cover(t) { if (!t) return ""; const k = coverKey(t); return covers[k] ? "file://" + coverDir + "/" + k + ".jpg" : "" }
            function toggleFav(p) { const f = Object.assign({}, favs); if (f[p]) delete f[p]; else f[p] = true; favs = f; App.save("favs.json", f) }

            property string query: ""
            readonly property var albums: {
                const m = {}; for (const t of tracks) { const k = t.al || "Без альбома"; if (!m[k]) m[k] = { name: k, artist: t.a, first: t, n: 0 }; m[k].n++ }
                return Object.values(m).sort((a, b) => a.name.localeCompare(b.name))
            }
            readonly property var artists: {
                const m = {}; for (const t of tracks) { const k = t.a || "Неизвестный исполнитель"; if (!m[k]) m[k] = { name: k, first: t, n: 0 }; m[k].n++ }
                return Object.values(m).sort((a, b) => a.name.localeCompare(b.name))
            }
            readonly property var list: {
                let l = tracks
                if (view === "favs") l = l.filter(t => favs[t.path])
                else if (view.indexOf("album:") === 0) { const a = view.substring(6); l = l.filter(t => (t.al || "Без альбома") === a) }
                else if (view.indexOf("artist:") === 0) { const a = view.substring(7); l = l.filter(t => (t.a || "Неизвестный исполнитель") === a) }
                const q = query.toLowerCase()
                if (q) l = l.filter(t => (t.t + " " + t.a + " " + t.al).toLowerCase().indexOf(q) !== -1)
                return l
            }

            // ---------- проигрыватель ----------
            property var queue: []
            property int qi: -1
            readonly property var now: qi >= 0 && qi < queue.length ? queue[qi] : null
            property bool shuffle: false
            property string rep: "off"        // off | all | one
            property var order: []
            function playList(l, i) {
                queue = l.slice(); qi = i
                order = l.map((_, k) => k); if (shuffle) { for (let k = order.length - 1; k > 0; k--) { const j = Math.floor(Math.random() * (k + 1)); [order[k], order[j]] = [order[j], order[k]] } }
                player.source = url(queue[qi].path); player.play()
            }
            function step(d) {
                if (queue.length === 0) return
                if (d < 0 && player.position > 3000) { player.position = 0; return }
                let pos = order.indexOf(qi) + d
                if (pos >= order.length) { if (rep === "all") pos = 0; else { player.stop(); return } }
                if (pos < 0) pos = order.length - 1
                qi = order[pos]; player.source = url(queue[qi].path); player.play()
            }
            function toggle() { if (!now) { if (list.length) playList(list, 0); return } player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play() }
            function savePlayer() { App.save("player.json", { vol: aout.volume, shuffle: shuffle, rep: rep }) }
            onShuffleChanged: savePlayer()
            onRepChanged: savePlayer()
            MediaPlayer {
                id: player
                audioOutput: AudioOutput { id: aout; volume: 0.7; onVolumeChanged: root.savePlayer() }
                onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) { if (root.rep === "one") { position = 0; play() } else root.step(1) }
            }

            // ---------- боковая панель ----------
            Rectangle {
                id: side; width: 210; height: parent.height - bar.height; color: Theme.sidebar
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.sep }
                Column {
                    x: 10; y: 10; width: parent.width - 20; spacing: 1
                    SrchField { width: parent.width; placeholder: "Поиск музыки"; onTextChanged: root.query = text }
                    SideTitle { text: "Медиатека" }
                    SideItem { icon: "music_note"; iconColor: Theme.red; text: "Песни"; badge: root.tracks.length; selected: root.view === "songs"; onClicked: root.view = "songs" }
                    SideItem { icon: "album"; iconColor: Theme.red; text: "Альбомы"; selected: root.view === "albums" || root.view.indexOf("album:") === 0; onClicked: root.view = "albums" }
                    SideItem { icon: "account_outline"; iconColor: Theme.red; text: "Исполнители"; selected: root.view === "artists" || root.view.indexOf("artist:") === 0; onClicked: root.view = "artists" }
                    SideTitle { text: "Плейлисты" }
                    SideItem { icon: "heart"; iconColor: Theme.red; text: "Избранное"; badge: Object.keys(root.favs).length || ""; selected: root.view === "favs"; onClicked: root.view = "favs" }
                }
                Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 12; x: 18; visible: root.scanning; text: "Поиск музыки…"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
            }

            // ---------- содержимое ----------
            Item {
                id: main
                anchors.left: side.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: bar.top
                readonly property bool grid: root.view === "albums" || root.view === "artists"
                readonly property string heading: root.view === "songs" ? "Песни" : root.view === "favs" ? "Избранное" : root.view === "albums" ? "Альбомы" : root.view === "artists" ? "Исполнители" : root.view.substring(root.view.indexOf(":") + 1)
                Row {
                    id: head; x: 24; y: 18; spacing: 12
                    IconBtn { visible: root.view.indexOf(":") !== -1; icon: "chevron_left"; size: 22; anchors.verticalCenter: parent.verticalCenter; onClicked: root.view = root.view.indexOf("album:") === 0 ? "albums" : "artists" }
                    Image { visible: root.view.indexOf("album:") === 0 && source != ""; width: 64; height: 64; source: root.view.indexOf("album:") === 0 && root.list.length ? root.cover(root.list[0]) : ""; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: main.heading; color: Theme.fg; font.family: Theme.font; font.pixelSize: 26; font.weight: Font.Bold }
                        Text { visible: !main.grid; text: root.list.length + " песен · " + Math.round(root.list.reduce((a, t) => a + (t.d || 0), 0) / 60) + " мин"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    }
                }
                Row {
                    visible: !main.grid && root.list.length > 0
                    anchors.right: parent.right; anchors.rightMargin: 20; y: 28; spacing: 8
                    Btn { text: "▶  Слушать"; primary: true; onClicked: { root.shuffle = false; root.playList(root.list, 0) } }
                    Btn { text: "Перемешать"; onClicked: { root.shuffle = true; root.playList(root.list, Math.floor(Math.random() * root.list.length)) } }
                }
                // список песен
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: songs
                    visible: !main.grid
                    anchors.fill: parent; anchors.topMargin: 92; anchors.leftMargin: 14; anchors.rightMargin: 14
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    model: root.list
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool playing: root.now && root.now.path === modelData.path
                        width: songs.width; height: 46; radius: 8
                        color: rm.containsMouse ? Theme.hover : (index % 2 ? (Theme.light ? "#06000000" : "#06ffffff") : "transparent")
                        Item { x: 8; width: 26; height: parent.height
                            Text { anchors.centerIn: parent; visible: !row.playing; text: row.index + 1; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                            Glyph { anchors.centerIn: parent; visible: row.playing; name: player.playbackState === MediaPlayer.PlayingState ? "volume_high" : "pause"; size: 15; color: Theme.red } }
                        Rectangle { x: 42; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 5; color: Theme.card; clip: true
                            Image { anchors.fill: parent; source: root.cover(row.modelData); sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Glyph { anchors.centerIn: parent; visible: root.cover(row.modelData) === ""; name: "music_note"; size: 16; color: Theme.faint } }
                        Column { x: 88; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.42
                            Text { width: parent.width; text: row.modelData.t; elide: Text.ElideRight; color: row.playing ? Theme.red : Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
                            Text { width: parent.width; text: row.modelData.a || "Неизвестный исполнитель"; elide: Text.ElideRight; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 } }
                        Text { x: parent.width * 0.42 + 100; width: parent.width * 0.32; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.al; elide: Text.ElideRight; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                        Glyph { anchors.right: dur.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; name: root.favs[row.modelData.path] ? "heart" : "heart_outline"; size: 16; color: root.favs[row.modelData.path] ? Theme.red : Theme.faint
                            visible: rm.containsMouse || !!root.favs[row.modelData.path]
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.toggleFav(row.modelData.path) } }
                        Text { id: dur; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: root.tm(row.modelData.d); color: Theme.faint; font.family: Theme.font; font.pixelSize: 12; font.features: { "tnum": 1 } }
                        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; z: -1; onDoubleClicked: root.playList(root.list, row.index)
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [
                                { text: "Слушать", icon: "play", action: () => root.playList(root.list, row.index) },
                                { text: root.favs[row.modelData.path] ? "Убрать из избранного" : "В избранное", icon: "heart_outline", action: () => root.toggleFav(row.modelData.path) },
                                { text: "Показать в папке", icon: "folder_open_outline", action: () => App.portal("reveal", row.modelData.path) }]) } } }
                    }
                }
                // сетка альбомов / исполнителей
                GridView {
                    ScrollBar.vertical: ThinBar {}
                    id: ag
                    visible: main.grid
                    anchors.fill: parent; anchors.topMargin: 84; anchors.leftMargin: 16; anchors.rightMargin: 16
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    readonly property int cols: Math.max(2, Math.floor(width / 190))
                    cellWidth: width / cols; cellHeight: cellWidth + 46
                    model: root.view === "albums" ? root.albums : root.artists
                    delegate: Item {
                        id: al
                        required property var modelData
                        width: ag.cellWidth; height: ag.cellHeight
                        Rectangle {
                            id: art; x: 8; y: 4; width: parent.width - 16; height: width; radius: root.view === "artists" ? width / 2 : 10; color: Theme.card; clip: true
                            Image { anchors.fill: parent; source: root.cover(al.modelData.first); sourceSize: Qt.size(400, 400); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Glyph { anchors.centerIn: parent; visible: root.cover(al.modelData.first) === ""; name: root.view === "artists" ? "account_music" : "album"; size: 54; color: Theme.faint }
                            scale: am.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                        }
                        Text { anchors.top: art.bottom; anchors.topMargin: 6; x: 10; width: parent.width - 20; text: al.modelData.name; elide: Text.ElideRight; horizontalAlignment: root.view === "artists" ? Text.AlignHCenter : Text.AlignLeft; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
                        Text { anchors.top: art.bottom; anchors.topMargin: 24; x: 10; width: parent.width - 20; text: root.view === "albums" ? (al.modelData.artist || "") : al.modelData.n + " песен"; elide: Text.ElideRight; horizontalAlignment: root.view === "artists" ? Text.AlignHCenter : Text.AlignLeft; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: root.view = (root.view === "albums" ? "album:" : "artist:") + al.modelData.name }
                    }
                }
                Column {
                    anchors.centerIn: parent; spacing: 8; visible: root.tracks.length === 0 && !root.scanning
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "music_note"; size: 56; color: Theme.faint }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Музыки пока нет"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Положите файлы MP3, FLAC, OGG или M4A в папку «Музыка»"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                }
            }

            // ---------- панель воспроизведения ----------
            Rectangle {
                id: bar
                anchors.bottom: parent.bottom; width: parent.width; height: 76
                color: Theme.light ? "#f0f0f3" : "#202128"
                Rectangle { width: parent.width; height: 1; color: Theme.sep }
                Row {
                    x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12; width: parent.width * 0.3
                    Rectangle { width: 52; height: 52; radius: 6; color: Theme.card; clip: true
                        Image { anchors.fill: parent; source: root.cover(root.now); sourceSize: Qt.size(104, 104); fillMode: Image.PreserveAspectCrop }
                        Glyph { anchors.centerIn: parent; visible: root.cover(root.now) === ""; name: "music_note"; size: 22; color: Theme.faint }
                        scale: player.playbackState === MediaPlayer.PlayingState ? 1 : 0.9
                        Behavior on scale { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } } }
                    Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 64
                        Text { width: parent.width; text: root.now ? root.now.t : "Ничего не играет"; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { width: parent.width; text: root.now ? (root.now.a || "Неизвестный исполнитель") : ""; elide: Text.ElideRight; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 } }
                }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                        IconBtn { icon: "shuffle_variant"; active: root.shuffle; onClicked: root.shuffle = !root.shuffle }
                        IconBtn { icon: "skip_previous"; size: 22; onClicked: root.step(-1) }
                        Rectangle { width: 38; height: 38; radius: 19; color: Theme.fg
                            Glyph { anchors.centerIn: parent; anchors.horizontalCenterOffset: player.playbackState === MediaPlayer.PlayingState ? 0 : 2; name: player.playbackState === MediaPlayer.PlayingState ? "pause" : "play"; size: 22; color: Theme.window }
                            scale: pm.pressed ? 0.9 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } }
                            MouseArea { id: pm; anchors.fill: parent; onClicked: root.toggle() } }
                        IconBtn { icon: "skip_next"; size: 22; onClicked: root.step(1) }
                        IconBtn { icon: root.rep === "one" ? "repeat_once" : "repeat"; active: root.rep !== "off"; onClicked: root.rep = root.rep === "off" ? "all" : root.rep === "all" ? "one" : "off" }
                    }
                    Row {
                        spacing: 8
                        Text { width: 36; horizontalAlignment: Text.AlignRight; text: root.tm(player.position / 1000); color: Theme.faint; font.family: Theme.font; font.pixelSize: 10; font.features: { "tnum": 1 } }
                        MiniSlider { width: Math.min(420, win.width * 0.36); value: player.duration > 0 ? player.position / player.duration : 0; onMoved: v => player.position = v * player.duration }
                        Text { width: 36; text: root.tm(player.duration / 1000); color: Theme.faint; font.family: Theme.font; font.pixelSize: 10; font.features: { "tnum": 1 } }
                    }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Glyph { name: aout.volume === 0 ? "volume_off" : "volume_high"; size: 17; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                    MiniSlider { width: 100; anchors.verticalCenter: parent.verticalCenter; value: aout.volume; onMoved: v => aout.volume = v }
                }
            }
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Space) root.toggle()
                else if (e.key === Qt.Key_Right && e.modifiers & Qt.ControlModifier) root.step(1)
                else if (e.key === Qt.Key_Left && e.modifiers & Qt.ControlModifier) root.step(-1)
                else if (e.key === Qt.Key_Right) player.position = Math.min(player.duration, player.position + 10000)
                else if (e.key === Qt.Key_Left) player.position = Math.max(0, player.position - 10000)
                else if (e.key === Qt.Key_Up) aout.volume = Math.min(1, aout.volume + 0.05)
                else if (e.key === Qt.Key_Down) aout.volume = Math.max(0, aout.volume - 0.05)
                else return
                e.accepted = true
            }
            PopMenu { id: menu }
        }
    }
}
