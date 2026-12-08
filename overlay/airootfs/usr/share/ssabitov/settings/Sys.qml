// Ядро приложения «Настройки»: чтение/запись настроек и выполнение системных команд
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: sys
    readonly property string home: Quickshell.env("HOME")
    readonly property string user: Quickshell.env("USER") || "ssabitov"
    readonly property string cfgFile: home + "/.config/ssabitov/settings.json"
    readonly property string swayDir: home + "/.config/ssabitov/sway.d"

    // ---------- settings.json ----------
    property var cfg: ({})
    function get(k, d) { return cfg[k] !== undefined ? cfg[k] : d }
    function set(k, v) {
        let c = Object.assign({}, cfg); c[k] = v; cfg = c
        saveTimer.restart()
    }
    Timer {
        id: saveTimer; interval: 150
        onTriggered: sys.run(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv "$1.tmp" "$1"', "sh", sys.cfgFile, JSON.stringify(sys.cfg, null, 1)])
    }
    FileView {
        path: sys.cfgFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { sys.cfg = JSON.parse(text()) } catch (e) {} }
    }

    // ---------- команды ----------
    function run(cmd) { Quickshell.execDetached(cmd) }
    function sh(script) { Quickshell.execDetached(["sh", "-c", script]) }
    // выполнить и получить строки вывода: cb(lines, code)
    function query(cmd, cb) {
        const p = Qt.createQmlObject('import Quickshell.Io; Process { id: pp; property var out: []; stdout: SplitParser { onRead: data => pp.out.push(data) } }', sys)
        p.command = cmd
        p.exited.connect(code => { try { if (cb) cb(p.out, code) } finally { p.destroy() } })
        p.running = true
    }
    function q(script, cb) { query(["sh", "-c", script], cb) }
    // действие с правами администратора через проверенный помощник ssabitov-root
    // действия, ослабляющие защиту, требуют пароль — для них открывается окно терминала
    readonly property var needPassword: ["firewall off", "ntp off", "settime", "multilib"]
    function root(args, cb) {
        const k = args.join(" ")
        if (needPassword.some(p => k.indexOf(p) === 0)) {
            terminal("sudo /usr/local/bin/ssabitov-root " + args.map(a => "'" + String(a).replace(/'/g, "'\\''") + "'").join(" ") + " && echo '  Готово'")
            return
        }
        query(["sudo", "-n", "/usr/local/bin/ssabitov-root"].concat(args), (out, code) => { if (cb) cb(out, code); if (code !== 0) toast("Не удалось: " + (out.join(" ") || "нет прав")) })
    }
    // записать файл настроек Sway и применить команды сразу
    function sway(name, lines) {
        run(["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$3" > "$1/$2.conf"', "sh", swayDir, name, lines.join("\n")])
        for (const l of lines) if (l.trim() !== "" && !l.startsWith("#")) run(["swaymsg", l])
    }
    function terminal(cmd) { run(["foot", "-T", "Ssabitov", "sh", "-c", cmd + '; printf "\\n  Enter — закрыть "; read _'] ) }
    function toast(text) { run(["notify-send", "-a", "Настройки", "-i", "preferences-system", text]) }

    // ---------- общие сведения ----------
    property string hostname: ""
    property string realName: ""
    property bool isLive: false
    property string page: Quickshell.env("SSABITOV_SETTINGS_PAGE") || "wifi"
    property var picker: null          // всплывающий список окна
    Component.onCompleted: refreshIdentity()
    function refreshIdentity() {
        q('cat /etc/hostname 2>/dev/null; getent passwd "$USER" | cut -d: -f5 | cut -d, -f1; test -d /run/archiso && echo LIVE', out => {
            sys.hostname = out[0] || "ssabitov"
            sys.realName = out[1] || sys.user
            sys.isLive = out.indexOf("LIVE") !== -1
        })
    }
}
