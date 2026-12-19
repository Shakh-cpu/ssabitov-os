// Состояние и действия файлового менеджера
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: fm
    readonly property string home: App.home
    readonly property string trashDir: home + "/.local/share/Trash"
    readonly property string trash: "trash:"
    readonly property string computer: "computer:"
    // папки домашнего каталога с русскими названиями (как в macOS)
    readonly property var places: [
        { path: home, name: "Домашняя", icon: "home_outline", theme: "user-home" },
        { path: home + "/Desktop", name: "Рабочий стол", icon: "desktop_mac", theme: "folder-desktop" },
        { path: home + "/Documents", name: "Документы", icon: "file_document_outline", theme: "folder-documents" },
        { path: home + "/Downloads", name: "Загрузки", icon: "download_outline", theme: "folder-download" },
        { path: home + "/Pictures", name: "Изображения", icon: "image_outline", theme: "folder-pictures" },
        { path: home + "/Music", name: "Музыка", icon: "music_note", theme: "folder-music" },
        { path: home + "/Videos", name: "Видео", icon: "filmstrip", theme: "folder-videos" }
    ]
    function placeOf(path) { for (const p of places) if (p.path === path) return p; return null }
    function displayName(path) {
        if (path === trash) return "Корзина"
        if (path === computer) return "Этот компьютер"
        const p = placeOf(path); if (p) return p.name
        if (path === "/") return "Компьютер"
        return path.substring(path.lastIndexOf("/") + 1)
    }

    // ---------- навигация ----------
    property string cwd: App.arg !== "" ? App.arg : home
    property var backStack: []
    property var fwdStack: []
    property var items: []
    property bool loading: false
    property string error: ""
    function go(path, noHistory) {
        if (!path || path === cwd) { refresh(); return }
        if (!noHistory) { backStack = backStack.concat([cwd]); fwdStack = [] }
        cwd = path; query = ""; sel = ({}); anchor = ""
        refresh()
    }
    function goBack() { if (backStack.length === 0) return; fwdStack = [cwd].concat(fwdStack); const p = backStack[backStack.length - 1]; backStack = backStack.slice(0, -1); cwd = p; sel = ({}); refresh() }
    function goForward() { if (fwdStack.length === 0) return; backStack = backStack.concat([cwd]); const p = fwdStack[0]; fwdStack = fwdStack.slice(1); cwd = p; sel = ({}); refresh() }
    function goUp() { if (cwd === trash || cwd === computer) return; if (cwd === "/") { go(computer); return }; go(cwd.substring(0, cwd.lastIndexOf("/")) || "/") }

    property int gen: 0
    function refresh() {
        const g = ++gen
        loading = true; error = ""
        if (cwd === computer) { items = []; loading = false; return }
        if (cwd === trash) {
            App.qa('T="$1"; for f in "$T"/info/*.trashinfo; do [ -e "$f" ] || continue; n=$(basename "$f" .trashinfo); [ -e "$T/files/$n" ] || [ -L "$T/files/$n" ] || continue; p=$(sed -n "s/^Path=//p" "$f"); d=$(sed -n "s/^DeletionDate=//p" "$f"); if [ -d "$T/files/$n" ]; then t=d; s=0; else t=f; s=$(stat -c %s "$T/files/$n"); fi; printf "%s\\t%s\\t%s\\t%s\\t%s\\n" "$n" "$t" "$s" "$d" "$p"; done', [trashDir], out => {
                if (g !== gen) return
                items = out.map(l => l.split("\t")).filter(a => a.length >= 5).map(a => {
                    let orig = a[4]; try { orig = decodeURIComponent(a[4]) } catch (e) {}
                    return mk(a[0], trashDir + "/files/" + a[0], a[1] === "d", +a[2], Date.parse(a[3]) / 1000 || 0, orig)
                })
                loading = false
            })
        } else {
            App.qa('cd -- "$1" 2>/dev/null || exit 3; find . -mindepth 1 -maxdepth 1 -printf "%f\\t%Y\\t%s\\t%T@\\n"', [cwd], (out, code) => {
                if (g !== gen) return
                if (code !== 0) { error = "Папка недоступна"; items = []; loading = false; return }
                items = out.map(l => l.split("\t")).filter(a => a.length >= 4).map(a => mk(a[0], (cwd === "/" ? "" : cwd) + "/" + a[0], a[1] === "d", +a[2], +a[3], ""))
                loading = false
            })
            watcher.restartFor(cwd)
            App.qa('df -B1 --output=avail -- "$1" | tail -n1', [cwd], out => fm.free = +out[0] || 0)
        }
    }
    property real free: 0
    function mk(name, path, dir, size, mtime, orig) {
        const dot = name.lastIndexOf(".")
        const ext = !dir && dot > 0 ? name.substring(dot + 1).toLowerCase() : ""
        return { name: name, path: path, dir: dir, size: size, mtime: mtime, ext: ext, hidden: name.charAt(0) === ".", orig: orig, kind: kindOf(dir, ext) }
    }

    // ---------- вид и сортировка ----------
    property string view: "grid"        // grid | list
    property string sortKey: "name"     // name | mtime | size | kind
    property bool sortAsc: true
    property bool showHidden: false
    property int iconSize: 64
    Component.onCompleted: {
        App.load("prefs.json", {}, p => { if (p.view) fm.view = p.view; if (p.sortKey) fm.sortKey = p.sortKey; if (p.sortAsc !== undefined) fm.sortAsc = p.sortAsc; if (p.showHidden !== undefined) fm.showHidden = p.showHidden; if (p.iconSize) fm.iconSize = p.iconSize })
        refresh(); refreshDisks()
    }
    function savePrefs() { App.save("prefs.json", { view: view, sortKey: sortKey, sortAsc: sortAsc, showHidden: showHidden, iconSize: iconSize }) }
    onViewChanged: savePrefs()
    onShowHiddenChanged: savePrefs()
    function setSort(k) { if (sortKey === k) sortAsc = !sortAsc; else { sortKey = k; sortAsc = k === "name" || k === "kind" } savePrefs() }

    property string query: ""
    property var results: []
    property bool searching: false
    readonly property bool searchMode: query.length > 0
    readonly property var shown: {
        const src = searchMode ? results : items
        const list = src.filter(i => showHidden || !i.hidden || searchMode)
        const k = sortKey, a = sortAsc ? 1 : -1
        list.sort((x, y) => {
            if (x.dir !== y.dir) return x.dir ? -1 : 1      // папки сверху, как в Windows
            let r = 0
            if (k === "mtime") r = x.mtime - y.mtime
            else if (k === "size") r = x.size - y.size
            else if (k === "kind") r = natCmp(x.kind, y.kind)
            if (r === 0) r = natCmp(x.name, y.name)
            return r * a
        })
        return list
    }
    // естественная сортировка: «файл 2» раньше «файл 10», без учёта регистра
    function natCmp(a, b) {
        const ra = a.toLowerCase().match(/(\d+|\D+)/g) || [], rb = b.toLowerCase().match(/(\d+|\D+)/g) || []
        for (let i = 0; i < Math.min(ra.length, rb.length); i++) {
            const x = ra[i], y = rb[i]
            if (x === y) continue
            const nx = /^\d/.test(x), ny = /^\d/.test(y)
            if (nx && ny) return (+x) - (+y) || x.length - y.length
            return x.localeCompare(y)
        }
        return ra.length - rb.length
    }
    Timer { id: searchDelay; interval: 280; onTriggered: fm.runSearch() }
    onQueryChanged: { sel = ({}); if (query.length > 0) searchDelay.restart(); else results = [] }
    function runSearch() {
        if (query.length === 0) return
        const q = query, base = cwd === trash ? home : cwd
        searching = true
        App.qa('find "$1" -mindepth 1 -maxdepth 8 \\( -name ".*" -prune \\) -o -iname "*$2*" -printf "%p\\t%Y\\t%s\\t%T@\\n" 2>/dev/null | head -n 500', [base, q.replace(/[\[\]*?\\]/g, "")], out => {
            if (q !== fm.query) return
            results = out.map(l => l.split("\t")).filter(a => a.length >= 4).map(a => { const n = a[0].substring(a[0].lastIndexOf("/") + 1); const it = mk(n, a[0], a[1] === "d", +a[2], +a[3], ""); it.where = a[0].substring(0, a[0].lastIndexOf("/")); return it })
            searching = false
        })
    }

    // ---------- выделение ----------
    property var sel: ({})
    property string anchor: ""
    readonly property var selected: shown.filter(i => sel[i.path])
    readonly property int selCount: selected.length
    function isSel(p) { return !!sel[p] }
    function select(p, mods) {
        let s = Object.assign({}, sel)
        if (mods & Qt.ShiftModifier && anchor !== "") {
            const a = shown.findIndex(i => i.path === anchor), b = shown.findIndex(i => i.path === p)
            if (!(mods & Qt.ControlModifier)) s = {}
            for (let i = Math.min(a, b); i <= Math.max(a, b); i++) if (i >= 0) s[shown[i].path] = true
        } else if (mods & Qt.ControlModifier) {
            if (s[p]) delete s[p]; else s[p] = true
            anchor = p
        } else { s = {}; s[p] = true; anchor = p }
        sel = s
    }
    function selectOnly(p) { const s = {}; s[p] = true; sel = s; anchor = p }
    function selectAll() { const s = {}; for (const i of shown) s[i.path] = true; sel = s }
    function clearSel() { sel = ({}) }
    function setSel(paths) { const s = {}; for (const p of paths) s[p] = true; sel = s }

    // ---------- открыть ----------
    function open(it) {
        if (!it) return
        if (cwd === trash) return
        if (it.dir) go(it.path)
        else App.open(it.path)
    }
    function openSelected() { const s = selected; if (s.length === 1) open(s[0]); else for (const i of s) if (!i.dir) App.open(i.path) }

    // ---------- операции ----------
    property bool busy: false
    property string busyText: ""
    function op(text, script, args, done) {
        busy = true; busyText = text
        App.qa(script, args, (out, code) => {
            busy = false
            const errs = out.filter(l => l.indexOf("ERR ") === 0)
            if (errs.length > 0) toast("Не удалось: " + errs.map(e => e.substring(4)).join(", "))
            if (done) done(out, code)
            refresh()
        })
    }
    property var clipboard: []
    property bool clipCut: false
    function copy() { clipboard = selected.map(i => i.path); clipCut = false; toast(clipboard.length === 1 ? "Скопировано: «" + selected[0].name + "»" : "Скопировано объектов: " + clipboard.length) }
    function cut() { clipboard = selected.map(i => i.path); clipCut = true; toast(clipboard.length === 1 ? "Вырезано: «" + selected[0].name + "»" : "Вырезано объектов: " + clipboard.length) }
    readonly property string pasteScript: 'dest=$1; mode=$2; shift 2
for s; do
  b=$(basename -- "$s")
  case "$dest/" in "$s"/*) echo "ERR $b (папку нельзя поместить в саму себя)"; continue ;; esac
  [ "$mode" = move ] && [ "$(dirname -- "$s")" = "$dest" ] && continue
  t="$dest/$b"
  if [ -e "$t" ] || [ -L "$t" ]; then
    if [ -d "$s" ]; then n=$b; e=""; else n=${b%.*}; e=${b#"$n"}; [ -z "$n" ] && { n=$b; e=""; }; fi
    t="$dest/$n копия$e"; i=2
    while [ -e "$t" ]; do t="$dest/$n копия $i$e"; i=$((i+1)); done
  fi
  if [ "$mode" = move ]; then mv -n -- "$s" "$t" || echo "ERR $b"; else cp -a --reflink=auto -- "$s" "$t" || echo "ERR $b"; fi
  printf "OK %s\\n" "$t"
done'
    function paste(dest) {
        if (clipboard.length === 0 || (dest || cwd) === trash) return
        const d = dest || cwd, mode = clipCut ? "move" : "copy"
        op(clipCut ? "Перемещение…" : "Копирование…", pasteScript, [d, mode].concat(clipboard), out => {
            setSel(out.filter(l => l.indexOf("OK ") === 0).map(l => l.substring(3)))
            if (fm.clipCut) fm.clipboard = []
        })
    }
    function moveTo(paths, dest, copyMode) {
        paths = paths.filter(p => p !== dest)
        if (paths.length === 0 || dest === trash) { if (dest === trash) moveToTrash(paths); return }
        op(copyMode ? "Копирование…" : "Перемещение…", pasteScript, [dest, copyMode ? "copy" : "move"].concat(paths))
    }
    function moveToTrash(paths) {
        paths = paths || selected.map(i => i.path)
        if (paths.length === 0) return
        op("В корзину…", 'for p; do gio trash -- "$p" 2>/dev/null || echo "ERR $(basename -- "$p")"; done', paths,
           () => toast(paths.length === 1 ? "Перемещено в корзину" : "В корзину: " + paths.length))
    }
    function deleteForever(paths, done) {
        op("Удаление…", 'for p; do rm -rf -- "$p" || echo "ERR $(basename -- "$p")"; done', paths, done)
    }
    function trashDelete(list) {
        const args = []; for (const i of list) { args.push(i.path); args.push(trashDir + "/info/" + i.name + ".trashinfo") }
        deleteForever(args)
    }
    function restore(list) {
        const args = []; for (const i of list) { args.push(i.name); args.push(i.orig) }
        op("Восстановление…", 'T="$1"; shift; while [ $# -ge 2 ]; do n=$1; o=$2; shift 2; mkdir -p -- "$(dirname -- "$o")"; t=$o; [ -e "$t" ] && t="$o (восстановлено)"; mv -n -- "$T/files/$n" "$t" && rm -f -- "$T/info/$n.trashinfo" || echo "ERR $n"; done', [trashDir].concat(args),
           () => toast("Восстановлено"))
    }
    function emptyTrash() { op("Очистка корзины…", 'find "$1/files" "$1/info" -mindepth 1 -delete 2>/dev/null; true', [trashDir], () => toast("Корзина очищена")) }
    function uniqueName(base, ext) {
        const names = items.map(i => i.name)
        let n = base + ext, k = 2
        while (names.indexOf(n) !== -1) n = base + " " + (k++) + ext
        return n
    }
    function newFolder(cb) {
        const n = uniqueName("Новая папка", "")
        op("", 'mkdir -- "$1/$2"', [cwd, n], () => { selectOnly(cwd + "/" + n); if (cb) cb(n) })
    }
    function newFile(cb) {
        const n = uniqueName("Новый документ", ".txt")
        op("", ': > "$1/$2"', [cwd, n], () => { selectOnly(cwd + "/" + n); if (cb) cb(n) })
    }
    function rename(it, name) {
        name = name.trim()
        if (name === "" || name === it.name) return
        if (name.indexOf("/") !== -1 || name === "." || name === "..") { toast("Имя не может содержать «/»"); return }
        const dir = it.path.substring(0, it.path.lastIndexOf("/"))
        op("", '[ -e "$2" ] && { echo "ERR уже есть объект с таким именем"; exit 0; }; mv -n -- "$1" "$2" || echo "ERR $1"', [it.path, dir + "/" + name], () => selectOnly(dir + "/" + name))
    }
    function duplicate() { clipboard = selected.map(i => i.path); clipCut = false; paste(cwd) }
    function compress() {
        const s = selected; if (s.length === 0) return
        const base = s.length === 1 ? s[0].name.replace(/\.[^.]+$/, "") : "Архив"
        const n = uniqueName(base, ".zip")
        op("Сжатие…", 'd=$1; n=$2; shift 2; cd -- "$d" && bsdtar -a -cf "$n" -- "$@" || echo "ERR $n"', [cwd, n].concat(s.map(i => i.name)), () => selectOnly(cwd + "/" + n))
    }
    function extract(it) {
        const base = it.name.replace(/\.(tar\.)?[^.]+$/, "")
        const n = uniqueName(base, "")
        op("Распаковка…", 'mkdir -- "$2/$3" && bsdtar -xf "$1" -C "$2/$3" || echo "ERR $3"', [it.path, cwd, n], () => selectOnly(cwd + "/" + n))
    }
    readonly property var archives: ["zip", "rar", "7z", "tar", "gz", "tgz", "xz", "bz2", "zst"]

    // ---------- диски ----------
    property var disks: []
    function refreshDisks() {
        App.q('for d in /run/media/"$(id -un)"/*; do [ -d "$d" ] && echo "$d"; done', out => fm.disks = out)
    }

    // ---------- слежение за папкой ----------
    Process {
        id: watcher
        property string dir: ""
        function restartFor(d) { if (d === dir && running) return; running = false; dir = d; command = ["inotifywait", "-mq", "-e", "create,delete,moved_to,moved_from,close_write,attrib", "--format", "x", d]; running = true }
        stdout: SplitParser { onRead: _ => changed.restart() }
    }
    Timer { id: changed; interval: 300; onTriggered: if (!fm.busy) fm.refresh() }
    // флешки опрашиваем, только пока окно «Файлов» активно
    Timer { interval: 10000; running: Qt.application.state === Qt.ApplicationActive; repeat: true; onTriggered: fm.refreshDisks() }

    // ---------- типы и значки ----------
    readonly property var kinds: ({
        "jpg": "Изображение JPEG", "jpeg": "Изображение JPEG", "png": "Изображение PNG", "webp": "Изображение WebP", "gif": "Анимация GIF", "bmp": "Изображение BMP", "svg": "Рисунок SVG", "heic": "Фото HEIC", "avif": "Изображение AVIF", "tiff": "Изображение TIFF", "ico": "Значок",
        "mp4": "Видео MP4", "mkv": "Видео MKV", "webm": "Видео WebM", "mov": "Видео MOV", "avi": "Видео AVI", "m4v": "Видео",
        "mp3": "Аудио MP3", "flac": "Аудио FLAC", "ogg": "Аудио OGG", "wav": "Аудио WAV", "m4a": "Аудио M4A", "opus": "Аудио Opus", "aac": "Аудио AAC",
        "pdf": "Документ PDF", "txt": "Текст", "md": "Markdown", "doc": "Документ Word", "docx": "Документ Word", "odt": "Документ", "rtf": "Документ RTF",
        "xls": "Таблица Excel", "xlsx": "Таблица Excel", "ods": "Таблица", "csv": "Таблица CSV", "ppt": "Презентация", "pptx": "Презентация", "odp": "Презентация",
        "zip": "Архив ZIP", "rar": "Архив RAR", "7z": "Архив 7z", "tar": "Архив TAR", "gz": "Архив GZ", "tgz": "Архив", "xz": "Архив XZ", "zst": "Архив",
        "exe": "Программа Windows", "msi": "Установщик Windows", "bat": "Сценарий Windows", "iso": "Образ диска", "sh": "Сценарий", "py": "Python", "js": "JavaScript", "html": "Веб-страница", "css": "Стили CSS", "json": "JSON", "qml": "QML", "c": "Код C", "cpp": "Код C++", "cs": "Код C#", "java": "Java", "apk": "Приложение Android", "torrent": "Торрент", "ttf": "Шрифт", "otf": "Шрифт", "desktop": "Ярлык" })
    function kindOf(dir, ext) { return dir ? "Папка" : (kinds[ext] || (ext ? "Файл " + ext.toUpperCase() : "Файл")) }
    readonly property var images: ["jpg", "jpeg", "png", "webp", "gif", "bmp", "svg", "ico", "avif", "tiff"]
    function isImage(it) { return !it.dir && images.indexOf(it.ext) !== -1 }
    function isText(it) { return !it.dir && ["txt", "md", "sh", "py", "js", "html", "css", "json", "qml", "c", "cpp", "cs", "java", "conf", "ini", "log", "csv", "xml", "yml", "yaml", "toml", ""].indexOf(it.ext) !== -1 && it.size < 2000000 }
    function themeIcon(name, vendored) {
        const p = Quickshell.iconPath(name, true)
        return p !== "" ? p : Theme.assets + "apps/" + (vendored || "text-x-generic") + ".svg"
    }
    function iconFor(it) {
        if (it.dir) { const p = placeOf(it.path); return themeIcon(p ? p.theme : "folder", "folder") }
        const e = it.ext
        if (["mp3", "flac", "ogg", "wav", "m4a", "opus", "aac"].indexOf(e) !== -1) return themeIcon("audio-x-generic", "audio-x-generic")
        if (["mp4", "mkv", "webm", "mov", "avi", "m4v"].indexOf(e) !== -1) return themeIcon("video-x-generic", "video-x-generic")
        if (images.indexOf(e) !== -1) return themeIcon("image-x-generic", "image-x-generic")
        if (e === "pdf") return themeIcon("application-pdf", "application-pdf")
        if (archives.indexOf(e) !== -1) return themeIcon("package-x-generic", "package-x-generic")
        if (e === "exe" || e === "msi" || e === "bat") return themeIcon("application-x-ms-dos-executable", "application-x-ms-dos-executable")
        if (e === "sh") return themeIcon("application-x-shellscript", "application-x-shellscript")
        if (["doc", "docx", "odt", "rtf"].indexOf(e) !== -1) return themeIcon("x-office-document", "text-x-generic")
        if (["xls", "xlsx", "ods", "csv"].indexOf(e) !== -1) return themeIcon("x-office-spreadsheet", "text-x-generic")
        if (["ppt", "pptx", "odp"].indexOf(e) !== -1) return themeIcon("x-office-presentation", "text-x-generic")
        if (e === "py") return themeIcon("text-x-python", "text-x-generic")
        if (e === "html") return themeIcon("text-html", "text-x-generic")
        if (e === "iso") return themeIcon("application-x-cd-image", "package-x-generic")
        return themeIcon("text-x-generic", "text-x-generic")
    }
    function fileUrl(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }
    function dateText(t) {
        if (!t) return "—"
        const d = new Date(t * 1000), now = new Date()
        const hm = App.pad(d.getHours()) + ":" + App.pad(d.getMinutes())
        if (d.toDateString() === now.toDateString()) return "Сегодня, " + hm
        const y = new Date(now); y.setDate(now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "Вчера, " + hm
        return d.toLocaleDateString(Qt.locale("ru_RU"), "d MMM yyyy") + ", " + hm
    }

    // ---------- сообщения ----------
    signal toast(string text)
}
