// Оформление Ssabitov: читается из ~/.config/ssabitov/settings.json и меняется на лету
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: th
    readonly property string font: "Inter"
    readonly property string assets: "file:///usr/share/ssabitov/"

    // ---------- настройки пользователя (по умолчанию) ----------
    property var cfg: ({})
    function opt(k, d) { return cfg[k] !== undefined ? cfg[k] : d }
    readonly property bool light: opt("theme", "dark") === "light"
    readonly property color accent: opt("accent", "#0a84ff")
    readonly property int dockSize: opt("dockSize", 0)
    readonly property bool dockMagnify: opt("dockMagnify", true)
    readonly property bool clock24: opt("clock24", true)
    readonly property bool clockSeconds: opt("clockSeconds", false)
    readonly property bool showStats: opt("showStats", true)
    readonly property bool showDate: opt("showDate", true)
    readonly property bool batteryPercent: opt("batteryPercent", true)
    readonly property int deskIcon: opt("deskIcon", 58)
    readonly property bool reduceMotion: opt("reduceMotion", false)
    // лёгкий режим для слабых ПК: включается сам (ssabitov-session) или вручную в «Настройках»
    readonly property bool lite: opt("perf", "auto") === "lite" || (opt("perf", "auto") === "auto" && Quickshell.env("SSABITOV_LITE") === "1")
    readonly property bool nightLight: opt("nightLight", false)
    readonly property string nightMode: opt("nightMode", "auto")      // auto — по закату, always — всегда
    readonly property int nightTemp: opt("nightTemp", 4200)
    readonly property int lockMin: opt("lockMin", 0)                   // 0 — никогда
    readonly property int offMin: opt("offMin", 0)
    readonly property bool lockOnLid: opt("lockOnLid", true)

    FileView {
        id: cfgFile
        path: Quickshell.env("HOME") + "/.config/ssabitov/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { const n = JSON.parse(text()); if (JSON.stringify(n) !== JSON.stringify(th.cfg)) th.cfg = n } catch (e) {} }
    }
    function reloadCfg() { cfgFile.reload() }
    // страховка: файл заменяется целиком (rename) — слежение иногда теряется, поэтому раз в несколько секунд перечитываем
    Timer { interval: 12000; running: true; repeat: true; onTriggered: cfgFile.reload() }

    // ---------- цвета ----------
    readonly property color fg: light ? "#1d1d1f" : "#ffffff"
    readonly property color dim: light ? "#55595f" : "#b9c0d0"
    readonly property color faint: light ? "#8a8e96" : "#7d8598"
    readonly property color glass: light ? "#f2f6f6f8" : "#f01b1d25"
    readonly property color glassHi: light ? "#f7ffffff" : "#e6222530"
    readonly property color stroke: light ? "#1f000000" : "#26ffffff"
    readonly property color card: light ? "#0f000000" : "#1cffffff"
    readonly property color cardHi: light ? "#1c000000" : "#2effffff"
    readonly property color hover: light ? "#1a000000" : "#26ffffff"
    readonly property color titleInk: light ? "#1d1d1f" : "#e8eaf0"
    readonly property color barBg: light ? "#b8f2f2f5" : "#70000000"
    readonly property color barFg: light ? "#1d1d1f" : "#ffffff"
    readonly property color track: light ? "#26000000" : "#33ffffff"
    readonly property color blue: accent
    readonly property color green: "#30d158"
    readonly property color red: "#ff453a"
    readonly property color orange: "#ff9f0a"
    readonly property color yellow: "#ffd60a"
    readonly property color purple: "#bf5af2"
    // окна приложений
    readonly property color window: light ? "#f6f6f8" : "#1d1e24"
    readonly property color sidebar: light ? "#e9e9ee" : "#24252d"
    readonly property color toolbar: light ? "#f6f6f8" : "#1d1e24"
    readonly property color field: light ? "#ffffff" : "#2b2c35"
    readonly property color sep: light ? "#16000000" : "#14ffffff"
    readonly property color selText: "#ffffff"
    readonly property string mono: "JetBrainsMono Nerd Font"

    // скорости (при «меньше движения» почти без анимаций)
    readonly property int fast: reduceMotion ? 1 : lite ? 90 : 140
    readonly property int normal: reduceMotion ? 1 : lite ? 160 : 240
    readonly property int slow: reduceMotion ? 1 : lite ? 220 : 380
    // «пружинные» анимации появления (в лёгком режиме — без отскока)
    readonly property int spring: reduceMotion ? 1 : lite ? 200 : 460
    readonly property real overshoot: lite ? 0 : 1.15

    function backOut(p) { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2) }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }
    // значок под текущую тему (в светлой — тёмный)
    function icon(name) { return assets + "icons/" + name + (light && name !== "speaker-dark" && name !== "sun" ? "-dark" : "") + ".svg" }
    // всегда белый значок (на цветном фоне)
    function iconW(name) { return assets + "icons/" + name + ".svg" }
}
