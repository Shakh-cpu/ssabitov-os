// Блокировка экрана Ssabitov: защищённая блокировка Wayland + проверка пароля через PAM
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick

Scope {
    id: ls
    property bool locked: false
    property bool busy: false
    property string errorText: ""
    property string wallpaper: "/usr/share/backgrounds/ssabitov/lock.png"
    property string displayName: "Ssabitov"
    property string pending: ""

    function lock() { if (locked) return; errorText = ""; busy = false; locked = true }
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
            if (result === PamResult.Success) { ls.locked = false; ls.errorText = ""; Quickshell.execDetached(["ssabitov-sound", "unlock"]) }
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
            }
        }
    }
}
