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

    // /etc/ssabitov/user: 1-я строка — логин, 2-я — отображаемое имя (пишет установщик)
    FileView {
        path: "/etc/ssabitov/user"
        onLoaded: {
            const l = text().split("\n")
            if (l[0] && l[0].trim() !== "") root.user = l[0].trim()
            if (l[1] && l[1].trim() !== "") root.displayName = l[1].trim()
            else root.displayName = root.user
        }
    }

    function submit(pw) {
        if (busy) return
        pending = pw; busy = true; errorText = ""
        Greetd.createSession(root.user)
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(root.pending)
            else Greetd.respond("")
        }
        function onAuthFailure(message) { root.pending = ""; root.busy = false; root.errorText = "Неверный пароль" }   // сессию greetd закрывает сам
        function onError(error) { root.pending = ""; root.busy = false; root.errorText = "Ошибка входа: " + error }
        function onReadyToLaunch() { Greetd.launch(["/usr/local/bin/ssabitov-session"], ["SSABITOV_FROM_GREETER=1"]) }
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
            }
        }
    }
}
