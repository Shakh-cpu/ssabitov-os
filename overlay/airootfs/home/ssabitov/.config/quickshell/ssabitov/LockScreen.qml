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

    function lock() { if (locked) return; errorText = ""; busy = false; faceState = ""; locked = true; faceReady = false; faceStatus.running = true }

    // ---------- Face ID: разблокировка по лицу (ssabitov-face, всё локально) ----------
    property string faceState: ""
    property bool faceReady: false
    Process {
        id: faceStatus
        command: ["ssabitov-face", "status"]
        stdout: SplitParser { onRead: l => { if (l.indexOf("enrolled") === 0) ls.faceReady = Theme.opt("faceUnlock", true) } }
    }
    Process {
        id: faceRun
        command: ["ssabitov-face", "verify", "--timeout", "6"]
        onExited: code => {
            if (!ls.locked) return
            if (code === 0) { ls.faceState = "ok"; faceOk.restart() }
            else ls.faceState = code === 5 ? "nocam" : "fail"
        }
    }
    Timer { id: faceOk; interval: 450; onTriggered: { ls.locked = false; ls.faceState = ""; Quickshell.execDetached(["ssabitov-sound", "unlock"]) } }
    function tryFace() {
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
