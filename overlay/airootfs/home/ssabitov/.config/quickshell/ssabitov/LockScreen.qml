// Блокировка экрана Ssabitov: защищённая блокировка Wayland + проверка пароля через PAM
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Io
import QtQuick

Scope {
    id: ls
    property bool locked: false
    property bool busy: false
    property string errorText: ""
    property string wallpaper: "/usr/share/backgrounds/ssabitov/lock.png"
    property string displayName: "Ssabitov"
    property string pending: ""

    function lock() {
        if (locked) return
        errorText = ""; busy = false; faceState = ""; woken = false; locked = true
        // готовность Face ID проверяется мгновенно (без загрузки OpenCV); прежний ответ не сбрасываем,
        // иначе, пока идёт проверка, экран показывал бы только пароль
        faceStatus.running = false; faceStatus.running = true
    }
    property bool woken: false           // экран блокировки уже «разбудили» (показан вход)
    Component.onCompleted: faceStatus.running = true

    // ---------- Face ID: разблокировка по лицу (ssabitov-face, всё локально) ----------
    property string faceState: ""
    property bool faceReady: false
    Process {
        id: faceStatus
        command: ["ssabitov-face", "status", "--fast"]
        property bool seen: false
        onRunningChanged: if (running) seen = false
        stdout: SplitParser { onRead: l => { if (l.indexOf("enrolled") === 0) faceStatus.seen = true } }
        onExited: {
            ls.faceReady = faceStatus.seen && Theme.opt("faceUnlock", true)
            // экран уже разбудили, пока шла проверка, — сразу включаем камеру
            if (ls.locked && ls.woken && ls.faceState === "") ls.tryFace()
        }
    }
    Process {
        id: faceRun
        command: ["ssabitov-face", "verify", "--timeout", "6"]
        onRunningChanged: if (running) faceGuard.restart(); else faceGuard.stop()
        onExited: code => {
            if (!ls.locked) return
            if (code === 0) { ls.faceState = "ok"; faceOk.restart() }
            else ls.faceState = code === 5 ? "nocam" : "fail"
        }
    }
    // камера «зависла» (занята другой программой и т.п.) — не ждём вечно, предлагаем повторить
    Timer { id: faceGuard; interval: 25000; onTriggered: { faceRun.running = false; if (ls.locked && ls.faceState === "scan") ls.faceState = "fail" } }
    Timer { id: faceOk; interval: 450; onTriggered: { ls.locked = false; ls.faceState = ""; Quickshell.execDetached(["ssabitov-sound", "unlock"]) } }
    function tryFace() {
        woken = true
        if (!faceReady || faceRun.running || busy || faceState === "ok") return
        faceState = "scan"; faceRun.running = true
    }
    function submit(pw) {
        if (busy) return
        pending = pw; busy = true; errorText = ""
        pam.start()
    }

    PamContext {
        id: pam
        config: "ssabitov-lock"
        onPamMessage: { if (responseRequired) respond(ls.pending) }
        onCompleted: result => {
            ls.busy = false; ls.pending = ""
            if (result === PamResult.Success) { faceRun.running = false; ls.faceState = ""; ls.locked = false; ls.errorText = ""; Quickshell.execDetached(["ssabitov-sound", "unlock"]) }
            else ls.errorText = "Неверный пароль"
        }
        onError: e => { ls.busy = false; ls.pending = ""; ls.errorText = "Не удалось проверить пароль" }
    }

    WlSessionLock {
        locked: ls.locked
        WlSessionLockSurface {
            color: "black"
            LockView {
                anchors.fill: parent
                wallpaper: ls.wallpaper
                displayName: ls.displayName
                busy: ls.busy
                errorText: ls.errorText
                onSubmit: pw => ls.submit(pw)
                faceState: ls.faceState
                onWoke: ls.tryFace()
            }
        }
    }
}
