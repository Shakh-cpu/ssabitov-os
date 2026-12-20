// =====================================================================
//  Ssabitov Shell 0.5 — корневой файл
// =====================================================================
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

ShellRoot {
    id: root

    // плавное появление рабочего стола после разблокировки
    property real boot: 0
    NumberAnimation { id: bootAnim; target: root; property: "boot"; from: 0; to: 1; duration: 1100; easing.type: Easing.OutCubic }

    Variants { model: Quickshell.screens; Wallpaper { required property var modelData; screen: modelData; boot: root.boot } }
    Variants { model: Quickshell.screens; Desktop { required property var modelData; screen: modelData; boot: root.boot } }
    Variants { model: Quickshell.screens; Bar { required property var modelData; screen: modelData; boot: root.boot } }
    Variants { model: Quickshell.screens; Dock { required property var modelData; screen: modelData; boot: root.boot } }

    WindowButtons {}
    Launchpad {}
    ControlCenter {}
    VolumePopup {}
    NotifCenter {}
    Overview {}
    Switcher { id: switcherWin }
    Menus { onLockRequested: lockScreen.lock() }
    Osd {}
    Toasts {}
    Spotlight {}
    Clipboard {}
    Welcome {}

    LockScreen {
        id: lockScreen
        displayName: Os.userName
        onLockedChanged: {
            Os.locked = locked
            if (locked) Os.close()
            else { bootAnim.restart(); Os.refreshWifi(); Os.refreshBt(false) }
        }
    }

    // каждый запуск начинается с экрана блокировки
    // (после входа через экран входа greetd пароль второй раз не спрашиваем)
    Component.onCompleted: {
        if (Quickshell.env("SSABITOV_FROM_GREETER") === "1") bootAnim.start()
        else lockScreen.lock()
    }

    // ---------- ночной режим (тёплые цвета) ----------
    property bool nightGate: true
    Timer { id: nightKick; interval: 400; onTriggered: root.nightGate = true }
    Process {
        running: Theme.nightLight && root.nightGate && !Os.locked
        command: Theme.nightMode === "always"
            ? ["wlsunset", "-t", "" + Theme.nightTemp, "-T", "" + (Theme.nightTemp + 1), "-S", "23:59", "-s", "00:01", "-d", "60"]
            : ["wlsunset", "-l", "43.24", "-L", "76.89", "-t", "" + Theme.nightTemp, "-T", "6500"]     // по закату в Алматы
        onCommandChanged: { root.nightGate = false; nightKick.restart() }
    }

    // одноразовый сброс: у тех, кто обновился, автоблокировка и выключение экрана по простою — «Никогда»
    // (ждём, пока настройки реально прочитаются с диска)
    property bool idleMigrated: false
    Connections {
        target: Theme
        function onCfgChanged() {
            if (root.idleMigrated) return
            root.idleMigrated = true
            // игровой режим не переживает перезапуск — возвращаем анимации и уведомления как были
            if (Theme.cfg.gameMode === true) Os.saveCfgMany({ gameMode: false, reduceMotion: Theme.opt("gmPrevMotion", false), dnd: Theme.opt("gmPrevDnd", false) })
            if (Theme.cfg.idleReset === undefined) { Os.saveCfg("lockMin", 0); Os.saveCfg("offMin", 0); Os.saveCfg("idleReset", 1) }
        }
    }

    // ---------- автоблокировка и выключение экрана при простое ----------
    property bool idleGate: true
    Timer { id: idleKick; interval: 400; onTriggered: root.idleGate = true }
    Process {
        running: root.idleGate
        command: {
            let c = ["swayidle", "-w"]
            if (Theme.lockMin > 0) c = c.concat(["timeout", "" + Theme.lockMin * 60, "ssabitov-shell lock"])
            if (Theme.offMin > 0) c = c.concat(["timeout", "" + Theme.offMin * 60, "swaymsg 'output * power off'", "resume", "swaymsg 'output * power on'"])
            return c.concat(["before-sleep", "ssabitov-shell lock", "lock", "ssabitov-shell lock"])
        }
        onCommandChanged: { root.idleGate = false; idleKick.restart() }
    }

    // ---------- уведомления от любых программ ----------
    NotificationServer {
        bodySupported: true
        imageSupported: true
        actionsSupported: false
        keepOnReload: false
        onNotification: n => {
            Os.notify(n.summary, n.body, n.image !== "" ? n.image : n.appIcon, n.appName !== "" ? n.appName : "Уведомление")
        }
    }

    // ---------- управление из терминала и горячих клавиш (ssabitov-shell …) ----------
    IpcHandler {
        target: "shell"
        function launcher(): void { Os.toggle("launcher") }
        function control(): void { Os.toggle("cc") }
        function notifications(): void { Os.toggle("notif") }
        function wallpapers(): void { Os.toggle("wall") }
        function overview(): void { if (Os.panel === "overview") Os.close(); else Os.snap(() => Os.show("overview")) }
        function switcher(): void { switcherWin.open(1) }
        function switcherBack(): void { switcherWin.open(-1) }
        function lock(): void { lockScreen.lock() }
        function lid(): void { if (Theme.lockOnLid) lockScreen.lock() }
        function settings(): void { Os.run(["ssabitov-settings"]) }
        function clearNotifications(): void { Os.clearHistory() }
        function dnd(on: string): void { Os.setDnd(on === "on" || (on === "toggle" && !Os.dnd)) }
        function open(name: string): void { Os.launch(Os.app(name)) }
        function setWallpaper(path: string): void { Os.setWallpaper(path) }
        function reloadSettings(): void { Theme.reloadCfg() }
        // ssabitov-shell volume up|down|mute, ssabitov-shell brightness up|down
        function volume(dir: string): void {
            if (dir === "mute") Os.toggleMute()
            else Os.setVolume(Os.volume + (dir === "up" ? 5 : -5))
            Os.osd("volume", Os.muted ? 0 : Os.volume)
        }
        function brightness(dir: string): void {
            if (!Os.hasBacklight) return
            Os.setBrightness(Os.brightness + (dir === "up" ? 5 : -5))
            Os.osd("brightness", Os.brightness)
        }
        function spotlight(): void { Os.toggle("spotlight") }
        // Store: программа установлена или удалена — сразу обновить Launchpad
        function appsChanged(): void { Os.refreshApps() }
        function clipboard(): void { Os.toggle("clipboard") }
        // ssabitov-shell gamemode on|off|toggle
        function gamemode(on: string): void { Os.setGameMode(on === "on" || (on === "toggle" && !Os.gameMode)) }
        function minimize(): void { for (const w of Os.windows) if (w.focused) Os.minimizeWindow(w.id) }
    }
}
