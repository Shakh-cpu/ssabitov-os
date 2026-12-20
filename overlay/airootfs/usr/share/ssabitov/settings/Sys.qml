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
    readonly property var pageDefs: [
        { id: "wifi", t: "Wi-Fi и сеть", i: "wifi", c: "#0a84ff", k: "интернет вайфай сеть ip кабель ethernet" },
        { id: "bt", t: "Bluetooth", i: "bluetooth", c: "#0a84ff", k: "блютуз наушники колонка мышь" },
        { group: "Система" },
        { id: "sound", t: "Звук", i: "volume", c: "#ff375f", k: "громкость микрофон динамики наушники" },
        { id: "display", t: "Экран", i: "monitor", c: "#5e5ce6", k: "разрешение масштаб ночной режим яркость монитор частота" },
        { id: "appearance", t: "Внешний вид", i: "palette", c: "#bf5af2", k: "тема светлая тёмная цвет акцент обои анимации" },
        { id: "desktop", t: "Рабочий стол и Dock", i: "dock", c: "#64d2ff", k: "док панель часы значки размер" },
        { id: "notif", t: "Уведомления", i: "bell", c: "#ff453a", k: "не беспокоить уведомления" },
        { id: "energy", t: "Аккумулятор и питание", i: "battery", c: "#30d158", k: "батарея питание сон блокировка экран выключение" },
        { id: "user", t: "Пользователь", i: "user", c: "#8e8e93", k: "пароль имя аккаунт" },
        { id: "lang", t: "Язык и регион", i: "globe", c: "#0a84ff", k: "язык русский английский раскладка регион" },
        { id: "time", t: "Дата и время", i: "clock", c: "#ff9f0a", k: "время дата часовой пояс алматы" },
        { id: "security", t: "Безопасность", i: "shield", c: "#30d158", k: "файрвол защита шифрование блокировка face id лицо распознавание камера luks" },
        { group: "Ввод" },
        { id: "keyboard", t: "Клавиатура", i: "keyboard", c: "#8e8e93", k: "клавиатура раскладка повтор язык переключение" },
        { id: "mouse", t: "Мышь и тачпад", i: "mouse", c: "#8e8e93", k: "мышь тачпад скорость прокрутка курсор" },
        { id: "shortcuts", t: "Горячие клавиши", i: "command", c: "#8e8e93", k: "сочетания клавиши горячие" },
        { group: "Программы" },
        { id: "defaults", t: "Приложения по умолчанию", i: "star", c: "#ff9f0a", k: "браузер по умолчанию открывать" },
        { id: "apps", t: "Программы", i: "grid", c: "#5e5ce6", k: "удалить установить приложения программы" },
        { id: "games", t: "Игры", i: "gamepad", c: "#ff375f", k: "игры steam fps производительность игровой режим" },
        { group: "Обслуживание" },
        { id: "storage", t: "Память и диск", i: "disk", c: "#8e8e93", k: "память диск место очистка кэш корзина озу" },
        { id: "updates", t: "Обновления", i: "refresh", c: "#0a84ff", k: "обновления обновить" },
        { id: "about", t: "О системе", i: "info", c: "#8e8e93", k: "о системе версия процессор имя компьютера" }
    ]

    // палитра «Настроек»
    readonly property color winBg: Theme.light ? "#f4f5f9" : "#cf0a0e24"
    readonly property color panelBg: Theme.light ? "#e9eaf0" : "#611a2144"
    readonly property color cardBg: Theme.light ? "#ffffff" : "#6b1c2348"
    readonly property color cardLine: Theme.light ? "#14000000" : "#24ffffff"
    function lighter(c, f) { return Qt.lighter(c, f) }
    function pageInfo(id) { for (const p of pageDefs) if (p.id === id) return p; return pageDefs[1] }
    function get(k, d) { return cfg[k] !== undefined ? cfg[k] : d }
    function set(k, v) {
        let c = Object.assign({}, cfg); c[k] = v; cfg = c
        saveTimer.restart()
    }
    Timer {
        id: saveTimer; interval: 150
        onTriggered: sys.run(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv "$1.tmp" "$1"; quickshell -c ssabitov ipc call shell reloadSettings >/dev/null 2>&1', "sh", sys.cfgFile, JSON.stringify(sys.cfg, null, 1)])
    }
    FileView {
        path: sys.cfgFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { sys.cfg = JSON.parse(text()) } catch (e) {} }
    }

    // ---------- команды ----------
    // поставить обои: записать путь и сразу сообщить оболочке (на случай, если она не следит за файлом)
    function setWall(path) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/.config/ssabitov" && printf "%s" "$1" > "$HOME/.config/ssabitov/wallpaper"; quickshell -c ssabitov ipc call shell setWallpaper "$1" >/dev/null 2>&1', "sh", path])
    }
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
    readonly property var needPassword: ["firewall off", "ntp off", "settime", "multilib", "guard off", "dns off", "drivers install"]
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
    property var imageChooser: null    // окно выбора картинки (обои)
    property var faceSetup: null       // мастер добавления лица (Face ID)
    Component.onCompleted: refreshIdentity()
    function refreshIdentity() {
        q('cat /etc/hostname 2>/dev/null; getent passwd "$USER" | cut -d: -f5 | cut -d, -f1; test -d /run/archiso && echo LIVE', out => {
            sys.hostname = out[0] || "ssabitov"
            sys.realName = out[1] || sys.user
            sys.isLive = out.indexOf("LIVE") !== -1
        })
    }
}
