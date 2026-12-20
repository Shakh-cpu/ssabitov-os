// Ssabitov — экран входа (запускается greetd до входа пользователя)
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import QtQuick

ShellRoot {
    id: root
    property string user: "ssabitov"
    property string displayName: "Ssabitov"
    property bool busy: false
    property string errorText: ""
    property string pending: ""
    // Face ID: сначала PAM пробует лицо (pam_exec ssabitov-face), потом просит пароль
    property string faceState: ""
    property bool faceReady: false
    property bool awaiting: false      // PAM ждёт пароль, а человек ещё не ввёл его
    property bool faceTried: false

    // /etc/ssabitov/user: 1-я строка — логин, 2-я — отображаемое имя (пишет установщик)
    FileView {
        path: "/etc/ssabitov/user"
        onLoaded: {
            const l = text().split("\n")
            if (l[0] && l[0].trim() !== "") root.user = l[0].trim()
            if (l[1] && l[1].trim() !== "") root.displayName = l[1].trim()
            else root.displayName = root.user
            faceStatus.running = true
        }
    }
    Process {
        id: faceStatus
        command: ["/usr/local/bin/ssabitov-face", "status", "--fast", root.user]
        stdout: SplitParser { onRead: l => { if (l.indexOf("enrolled") === 0) root.faceReady = true } }
        onExited: if (root.faceReady) root.startFace()
    }
    function startFace() {
        if (!faceReady || busy || awaiting || faceTried) return
        faceTried = true
        faceState = "scan"; pending = ""
        Greetd.createSession(root.user)
    }

    function submit(pw) {
        if (busy) return
        errorText = ""
        if (awaiting) { awaiting = false; busy = true; Greetd.respond(pw); return }
        if (faceState === "scan") { pending = pw; busy = true; return }    // ответим, как только PAM спросит пароль
        pending = pw; busy = true; faceState = faceReady && faceState !== "" ? faceState : ""
        Greetd.createSession(root.user)
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (!responseRequired) { Greetd.respond(""); return }
            // спрашивают пароль — значит, лицо не узнано (или Face ID выключен)
            if (root.faceState === "scan") root.faceState = "fail"
            if (root.pending !== "") { const p = root.pending; root.pending = ""; root.busy = true; Greetd.respond(p) }
            else { root.awaiting = true; root.busy = false }
        }
        function onAuthFailure(message) { root.pending = ""; root.awaiting = false; root.busy = false; root.errorText = "Неверный пароль" }   // сессию greetd закрывает сам
        function onError(error) { root.pending = ""; root.awaiting = false; root.busy = false; if (root.faceState === "scan") root.faceState = "fail"; root.errorText = "Ошибка входа: " + error }
        function onReadyToLaunch() { if (root.faceState === "scan") root.faceState = "ok"; Greetd.launch(["/usr/local/bin/ssabitov-session"], ["SSABITOV_FROM_GREETER=1"]) }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "black"
            LockView {
                anchors.fill: parent
                startInLogin: false
                displayName: root.displayName
                busy: root.busy
                errorText: root.errorText
                onSubmit: pw => root.submit(pw)
                faceState: root.faceState
                faceRetry: false
            }
        }
    }
}
