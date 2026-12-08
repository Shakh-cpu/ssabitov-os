// Общее ядро встроенных приложений Ssabitov: команды, файлы, просьбы к системе через портал
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: app
    readonly property string home: Quickshell.env("HOME")
    readonly property string arg: Quickshell.env("SSABITOV_ARG")
    readonly property bool sandboxed: Quickshell.env("SSABITOV_SANDBOX") === "1"
    readonly property string name: Quickshell.env("SSABITOV_APP")
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR")
    readonly property string dataDir: home + "/.local/share/ssabitov/sandbox/" + name

    // выполнить и получить строки вывода: cb(lines, code)
    function query(cmd, cb) {
        const p = Qt.createQmlObject('import Quickshell.Io; Process { id: pp; property var out: []; stdout: SplitParser { onRead: data => pp.out.push(data) } }', app)
        p.command = cmd
        p.exited.connect(code => { try { if (cb) cb(p.out, code) } finally { p.destroy() } })
        p.running = true
    }
    function q(script, cb) { query(["sh", "-c", script], cb) }
    function qa(script, args, cb) { query(["sh", "-c", script, "sh"].concat(args), cb) }
    function run(cmd) { Quickshell.execDetached(cmd) }

    // файлы приложения (JSON в одну строку)
    function load(file, def, cb) {
        query(["cat", "--", dataDir + "/" + file], (out, code) => {
            let v = def
            if (code === 0 && out.length > 0) { try { v = JSON.parse(out.join("\n")) } catch (e) {} }
            cb(v)
        })
    }
    function save(file, value) {
        run(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$3" > "$1/.$2.tmp" && mv -f "$1/.$2.tmp" "$1/$2"', "sh", dataDir, file, JSON.stringify(value)])
    }

    // просьба к системе (проверяется ssabitov-portal)
    property int reqN: 0
    function portal(action, data) {
        run(["sh", "-c", 'd="$1/ssabitov-portal"; [ -d "$d" ] || exit 0; f="r$$-$2"; printf "%s\\n%s\\n" "$3" "$4" > "$d/.$f" && mv "$d/.$f" "$d/$f"', "sh", runtime, String(Date.now()) + "-" + (reqN++), action, data])
    }
    function open(path) { if (sandboxed) portal("open", path); else run(["ssabitov-open", path]) }
    function notify(title, body) { if (sandboxed) portal("notify", title + "\t" + (body || "")); else run(["notify-send", title, body || ""]) }

    // утилиты
    function humanSize(b) {
        if (b < 1024) return b + " Б"
        const u = ["КБ", "МБ", "ГБ", "ТБ"]; let i = -1
        do { b /= 1024; i++ } while (b >= 1024 && i < u.length - 1)
        return (b >= 100 ? b.toFixed(0) : b.toFixed(1)).replace(".", ",") + " " + u[i]
    }
    function pad(n) { return n < 10 ? "0" + n : "" + n }
}
