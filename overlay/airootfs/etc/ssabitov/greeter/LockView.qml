// =====================================================================
//  Ssabitov OS — экран блокировки / входа
//  Общий вид для блокировки (WlSessionLock) и для экрана входа (greetd).
//  Подстраивается под любой размер экрана: всё считается от его размеров.
// =====================================================================
import Quickshell
import QtQuick

Item {
    id: lv

    // ---------- что передаёт родитель ----------
    property string wallpaper: "/usr/share/backgrounds/ssabitov/lock.png"
    property string displayName: "Ssabitov"
    property bool busy: false
    property string errorText: ""          // приходит от родителя, здесь НЕ присваивается (иначе ломается привязка)
    property string shownError: ""         // то, что реально показано под полем
    property bool startInLogin: false      // экран входа сразу показывает поле пароля
    signal submit(string password)
    // Face ID: "" — выключено, scan — ищем лицо, ok — узнали, fail — не узнали, nocam — нет камеры
    property string faceState: ""
    property bool faceRetry: true          // показывать «попробовать ещё раз» (на экране входа — нет)
    signal woke()

    // ---------- адаптивные размеры ----------
    readonly property real u: Math.max(0.45, portrait ? Math.min(width / 1080, height / 1920) * 1.25 : Math.min(width / 1920, height / 1080))
    readonly property bool portrait: height > width
    readonly property real dayPx: Math.min(height * 0.06, width * (portrait ? 0.075 : 0.042))

    property bool login: startInLogin
    property real lt: login ? 1 : 0                  // 0 = часы, 1 = вход
    Behavior on lt { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
    property real intro                               // появление при блокировке
    NumberAnimation on intro { from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }

    function backOut(p) { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2) }
    function showLogin() { if (!login) { login = true; idle.restart(); lv.woke() } pw.forceActiveFocus() }
    function trySubmit() { if (pw.text.length > 0 && !busy) lv.submit(pw.text) }

    onErrorTextChanged: { shownError = errorText; if (errorText !== "") { shake.restart(); pw.text = ""; pw.forceActiveFocus() } }
    onBusyChanged: {
        if (busy) { shownError = "" }
        else { pw.text = ""; pw.forceActiveFocus() }
    }

    FontLoader { id: display; source: "file:///usr/share/fonts/ssabitov/SsabitovDisplay-Regular.ttf" }
    SystemClock { id: clock }

    // если долго ничего не делать — вернуться к часам
    Timer { id: idle; interval: 20000; onTriggered: if (!lv.startInLogin && pw.text === "") lv.login = false }

    // ---------- обои ----------
    Rectangle { anchors.fill: parent; color: "#07080d" }
    Image {
        id: wall
        anchors.fill: parent
        source: "file://" + lv.wallpaper
        sourceSize: Qt.size(lv.width, lv.height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: lv.intro
        scale: 1.08 - 0.06 * lv.intro + 0.02 * lv.lt
    }
    // «размытие» для режима входа: копия в низком разрешении
    Image {
        anchors.fill: parent
        source: wall.source
        sourceSize: Qt.size(320, 180)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        opacity: lv.lt * 0.0
    }
    // затемнение сверху и снизу для читаемости
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.35 + 0.15 * lv.lt) }
            GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.05 + 0.25 * lv.lt) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.35 + 0.15 * lv.lt) }
        }
    }

    // ---------- ЧАСЫ (как в паке Ssabitov) ----------
    Column {
        id: clockCol
        anchors.horizontalCenter: parent.horizontalCenter
        y: lv.height * (lv.portrait ? 0.26 : 0.29) - 40 * lv.u * lv.lt + (1 - lv.intro) * 30 * lv.u
        spacing: lv.dayPx * 0.38
        opacity: lv.intro * (1 - lv.lt)
        visible: opacity > 0.01

        Text {
            id: dayText
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd").toUpperCase()
            font.family: display.name
            font.pixelSize: lv.dayPx
            font.letterSpacing: lv.dayPx * 0.62
            leftPadding: font.letterSpacing          // центрирование с учётом разрядки
            color: "#ffffff"
            style: Text.Raised; styleColor: "#40000000"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "d MMMM, yyyy").toUpperCase()
            font.family: display.name
            font.pixelSize: lv.dayPx * 0.29
            font.letterSpacing: lv.dayPx * 0.29 * 0.55
            leftPadding: font.letterSpacing
            color: "#f2f2f5"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "-  " + Qt.formatDateTime(clock.date, "HH:mm") + "  -"
            font.family: display.name
            font.pixelSize: lv.dayPx * 0.29
            font.letterSpacing: lv.dayPx * 0.29 * 0.5
            leftPadding: font.letterSpacing
            color: "#f2f2f5"
        }
    }

    // подсказка внизу
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 46 * lv.u
        text: "НАЖМИТЕ ЛЮБУЮ КЛАВИШУ"
        font.family: display.name
        font.pixelSize: Math.max(10, 13 * lv.u)
        font.letterSpacing: 5 * lv.u
        color: "#ffffff"
        opacity: (1 - lv.lt) * lv.intro * hintPulse.v
        QtObject { id: hintPulse; property real v: 0.55 }
        SequentialAnimation {
            running: !lv.login; loops: Animation.Infinite
            NumberAnimation { target: hintPulse; property: "v"; to: 0.2; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { target: hintPulse; property: "v"; to: 0.55; duration: 1400; easing.type: Easing.InOutSine }
        }
    }

    // ---------- ВХОД ----------
    Item {
        id: loginBox
        anchors.fill: parent
        opacity: lv.lt
        visible: opacity > 0.01

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: lv.height * 0.33 + (1 - lv.lt) * 40 * lv.u
            spacing: 22 * lv.u

            // логотип с красным свечением
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 200 * lv.u; height: 150 * lv.u
                scale: 0.6 + 0.4 * lv.backOut(lv.lt)
                Canvas {      // мягкое красное свечение за логотипом
                    anchors.centerIn: parent
                    width: parent.width * 2.4; height: parent.height * 2.2
                    opacity: glow.v
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        const g = c.createRadialGradient(width / 2, height / 2, 0, width / 2, height / 2, Math.min(width, height) / 2)
                        g.addColorStop(0, "rgba(255,40,40,0.6)")
                        g.addColorStop(0.45, "rgba(255,40,40,0.2)")
                        g.addColorStop(1, "rgba(255,40,40,0)")
                        c.fillStyle = g; c.fillRect(0, 0, width, height)
                    }
                    QtObject { id: glow; property real v: 0.9 }
                    SequentialAnimation {
                        running: lv.login; loops: Animation.Infinite
                        NumberAnimation { target: glow; property: "v"; to: 0.55; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { target: glow; property: "v"; to: 0.95; duration: 1800; easing.type: Easing.InOutSine }
                    }
                }
                Image {
                    anchors.fill: parent
                    source: "file:///usr/share/ssabitov/logo.svg"
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lv.displayName
                color: "#ffffff"
                font.family: "Inter"; font.pixelSize: Math.max(18, 40 * lv.u); font.weight: Font.Medium
            }

            Item { width: 1; height: 4 * lv.u }

            // поле пароля + кнопка
            Row {
                id: pwRow
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12 * lv.u
                property real shakeX: 0
                transform: Translate { x: pwRow.shakeX }

                Rectangle {
                    id: field
                    width: Math.min(lv.width * 0.8, 320 * Math.max(lv.u, 0.8))
                    height: Math.max(38, 50 * lv.u); radius: height / 2
                    color: "#40000000"
                    border.width: 1
                    border.color: lv.shownError !== "" ? "#ff5a5a" : (pw.activeFocus ? "#b3ffffff" : "#66ffffff")
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    TextInput {
                        id: pw
                        anchors.left: parent.left; anchors.leftMargin: parent.height * 0.42
                        anchors.right: eye.left; anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        echoMode: eye.shown ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "●"
                        color: "#ffffff"
                        font.family: "Inter"; font.pixelSize: field.height * 0.36
                        font.letterSpacing: eye.shown ? 0 : 3
                        clip: true
                        enabled: !lv.busy
                        focus: lv.login
                        onTextChanged: { idle.restart(); if (lv.shownError !== "") lv.shownError = "" }
                        Keys.onReturnPressed: lv.trySubmit()
                        Keys.onEnterPressed: lv.trySubmit()
                        Keys.onEscapePressed: { text = ""; if (!lv.startInLogin) lv.login = false }
                    }
                    Text {
                        anchors.left: pw.left; anchors.verticalCenter: parent.verticalCenter
                        visible: pw.text === ""
                        text: "Пароль"
                        color: "#99ffffff"
                        font.family: "Inter"; font.pixelSize: field.height * 0.34
                    }
                    // показать / скрыть пароль
                    Item {
                        id: eye
                        property bool shown: false
                        anchors.right: parent.right; anchors.rightMargin: parent.height * 0.3
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.height * 0.5; height: width
                        Canvas {
                            anchors.fill: parent
                            property bool s: eye.shown
                            onSChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d"); c.reset()
                                const w = width, h = height
                                c.strokeStyle = "rgba(255,255,255,0.85)"; c.lineWidth = Math.max(1.5, w * 0.07)
                                c.beginPath()
                                c.moveTo(w * 0.06, h * 0.5)
                                c.quadraticCurveTo(w * 0.5, h * 0.06, w * 0.94, h * 0.5)
                                c.quadraticCurveTo(w * 0.5, h * 0.94, w * 0.06, h * 0.5)
                                c.stroke()
                                c.beginPath(); c.arc(w * 0.5, h * 0.5, w * 0.15, 0, Math.PI * 2); c.stroke()
                                if (s) { c.beginPath(); c.moveTo(w * 0.15, h * 0.15); c.lineTo(w * 0.85, h * 0.85); c.stroke() }
                            }
                        }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { eye.shown = !eye.shown; pw.forceActiveFocus() } }
                    }
                }

                // круглая кнопка «войти»
                Rectangle {
                    id: go
                    width: field.height; height: width; radius: width / 2
                    color: goMa.containsMouse ? "#33ffffff" : "#26000000"
                    border.width: 1; border.color: "#80ffffff"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    scale: goMa.pressed ? 0.9 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    // стрелка
                    Canvas {
                        anchors.centerIn: parent
                        width: parent.width * 0.42; height: width
                        visible: !lv.busy
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            c.strokeStyle = "white"; c.lineWidth = Math.max(1.5, width * 0.09); c.lineCap = "round"; c.lineJoin = "round"
                            c.beginPath(); c.moveTo(width * 0.1, height / 2); c.lineTo(width * 0.9, height / 2)
                            c.moveTo(width * 0.58, height * 0.18); c.lineTo(width * 0.9, height / 2); c.lineTo(width * 0.58, height * 0.82); c.stroke()
                        }
                    }
                    // индикатор проверки
                    Rectangle {
                        anchors.centerIn: parent
                        visible: lv.busy
                        width: parent.width * 0.42; height: width; radius: width / 2
                        color: "transparent"
                        border.width: Math.max(2, width * 0.1); border.color: "#ffffff"
                        Rectangle { width: parent.width * 0.5; height: parent.height * 0.5; color: go.color; anchors.right: parent.right; anchors.top: parent.top }
                        RotationAnimation on rotation { running: lv.busy; from: 0; to: 360; duration: 800; loops: Animation.Infinite }
                    }
                    MouseArea { id: goMa; anchors.fill: parent; hoverEnabled: true; onClicked: lv.trySubmit() }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lv.shownError
                color: "#ff7b7b"
                font.family: "Inter"; font.pixelSize: Math.max(12, 15 * lv.u)
                opacity: lv.shownError !== "" ? 1 : 0
                visible: lv.shownError !== "" || lv.faceState === ""
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
            // Face ID: значок-рамка лица + подсказка
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: lv.faceState !== "" && lv.shownError === ""
                spacing: 10 * lv.u
                Item {
                    id: faceIc
                    width: Math.max(20, 26 * lv.u); height: width
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property color ink: lv.faceState === "ok" ? "#30d158" : lv.faceState === "fail" ? "#ff9f0a" : "#ffffff"
                    // четыре уголка рамки, как у Face ID
                    Repeater {
                        model: 4
                        Item {
                            required property int index
                            width: parent.width * 0.34; height: width
                            x: index % 2 === 0 ? 0 : parent.width - width
                            y: index < 2 ? 0 : parent.height - height
                            Rectangle { width: parent.width; height: Math.max(2, parent.width * 0.2); radius: height / 2; color: faceIc.ink; y: index < 2 ? 0 : parent.height - height }
                            Rectangle { height: parent.height; width: Math.max(2, parent.width * 0.2); radius: width / 2; color: faceIc.ink; x: index % 2 === 0 ? 0 : parent.width - width }
                        }
                    }
                    Text { anchors.centerIn: parent; text: lv.faceState === "ok" ? "✓" : "☺"; color: faceIc.ink; font.pixelSize: faceIc.width * 0.5 }
                    SequentialAnimation on opacity {
                        running: lv.faceState === "scan"; loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                        onStopped: faceIc.opacity = 1
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: lv.faceState === "scan" ? "Face ID: смотрите в камеру…"
                        : lv.faceState === "ok" ? "Лицо распознано"
                        : lv.faceState === "nocam" ? "Камера не найдена — введите пароль"
                        : "Лицо не распознано — введите пароль"
                    color: lv.faceState === "ok" ? "#30d158" : "#e6ffffff"
                    font.family: "Inter"; font.pixelSize: Math.max(12, 15 * lv.u)
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: lv.faceRetry && lv.faceState === "fail" && lv.shownError === ""
                text: "Нажмите, чтобы попробовать ещё раз"
                color: "#99ffffff"; font.family: "Inter"; font.pixelSize: Math.max(11, 13 * lv.u); font.underline: retryMa.containsMouse
                MouseArea { id: retryMa; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lv.woke() }
            }
        }

        // время мелко внизу в режиме входа
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * lv.u
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: display.name
            font.pixelSize: Math.max(12, 18 * lv.u); font.letterSpacing: 6 * lv.u
            color: "#ccffffff"
        }
    }

    // тряска при неверном пароле
    SequentialAnimation {
        id: shake
        loops: 1
        NumberAnimation { target: pwRow; property: "shakeX"; to: -14 * lv.u; duration: 50 }
        NumberAnimation { target: pwRow; property: "shakeX"; to: 12 * lv.u; duration: 70 }
        NumberAnimation { target: pwRow; property: "shakeX"; to: -8 * lv.u; duration: 70 }
        NumberAnimation { target: pwRow; property: "shakeX"; to: 5 * lv.u; duration: 60 }
        NumberAnimation { target: pwRow; property: "shakeX"; to: 0; duration: 60 }
    }

    // любая клавиша / клик / движение колеса открывает вход
    focus: true
    Keys.onPressed: e => { if (!lv.login) { lv.showLogin(); if (e.text.length > 0 && e.key !== Qt.Key_Escape) pw.text = e.text } }
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: lv.showLogin()
        onWheel: lv.showLogin()
    }
    Component.onCompleted: if (startInLogin) pw.forceActiveFocus()
}
