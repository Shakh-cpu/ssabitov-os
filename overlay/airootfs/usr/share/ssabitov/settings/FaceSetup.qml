// =====================================================================
//  Настройка Face ID: пароль → сканирование лица по кругу → готово.
//  Сканирует ssabitov-face (YuNet + SFace, локально). Пароль проверяет
//  sudo — без верного пароля лицо добавить нельзя.
//  Открывается поверх «Настроек»: Sys.faceSetup.open(готово => ...)
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: fs
    visible: false
    z: 120
    property string step: "password"     // password | scan | done | error
    property string stage: ""
    property int stageNo: 0
    property int stageCount: 5
    property string hint: ""
    property int progress: 0
    property string err: ""
    property var cb: null
    property int tick: 0
    readonly property string preview: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/ssabitov-face/enroll.png"

    function open(callback) {
        cb = callback; step = "password"; err = ""; progress = 0; hint = ""; stage = ""; stageNo = 0
        pw.text = ""; visible = true; pw.forceActiveFocus()
    }
    function close() { if (enroll.running) enroll.running = false; visible = false }
    function start() {
        if (pw.text === "") { err = "Введите пароль"; return }
        err = ""; step = "scan"; progress = 0; hint = "Запуск камеры…"; stage = "Подготовка"; stageNo = 0
        Quickshell.execDetached(["rm", "-f", preview])
        enroll.gotAny = false; enroll.errLines = []
        enroll.environment = { "SSABITOV_PW": pw.text }
        pw.text = ""
        enroll.running = true
    }

    Process {
        id: enroll
        property bool gotAny: false
        property var errLines: []
        command: ["sh", "-c", 'printf "%s\\n" "$SSABITOV_PW" | sudo -S -k -p "" /usr/local/bin/ssabitov-face enroll --preview "$1"', "sh", fs.preview]
        stdout: SplitParser {
            onRead: l => {
                enroll.gotAny = true
                if (l.indexOf("STAGE ") === 0) {
                    const p = l.split(" ")
                    fs.stageNo = parseInt(p[1]); fs.stageCount = parseInt(p[2]); fs.stage = p.slice(3).join(" "); fs.hint = ""
                } else if (l.indexOf("PROGRESS ") === 0) fs.progress = parseInt(l.slice(9))
                else if (l.indexOf("HINT ") === 0) fs.hint = l.slice(5)
                else if (l.indexOf("DONE") === 0) { fs.progress = 100; fs.step = "done"; if (fs.cb) fs.cb(true) }
                else if (l.indexOf("ERROR ") === 0) { fs.err = l.slice(6); fs.step = "error" }
            }
        }
        stderr: SplitParser { onRead: l => enroll.errLines.push(l) }
        onExited: code => {
            if (fs.step === "done") return
            if (!enroll.gotAny) {
                const t = enroll.errLines.join(" ")
                fs.err = /incorrect|Sorry|неверн|попытк|no password|пароль/i.test(t) || t === "" ? "Неверный пароль" : ("Не удалось запустить: " + t)
                fs.step = "password"; pw.forceActiveFocus()
                return
            }
            if (fs.step === "scan") { fs.err = "Сканирование прервано"; fs.step = "error" }
        }
    }
    // кадр с камеры обновляется ~10 раз в секунду
    Timer { interval: 100; repeat: true; running: fs.visible && fs.step === "scan"; onTriggered: fs.tick++ }

    MouseArea { anchors.fill: parent; onWheel: {} }
    Rectangle { anchors.fill: parent; color: "#99000000" }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: Math.min(parent.width - 60, 480); height: Math.min(parent.height - 50, 600)
        radius: 26
        color: Theme.light ? "#f7f7fa" : "#1f2129"
        border.color: Theme.stroke
        scale: fs.visible ? 1 : 0.95
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }

        // закрыть
        Rectangle {
            anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
            width: 30; height: 30; radius: 15; color: xm.containsMouse ? Theme.cardHi : Theme.card
            Text { anchors.centerIn: parent; text: "✕"; color: Theme.dim; font.pixelSize: 13 }
            MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: fs.close() }
        }

        // ---------- круг с камерой и делениями прогресса ----------
        Item {
            id: ring
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44; width: 250; height: 250
            // 72 деления по кругу, как у Face ID: заполняются по мере сканирования
            Repeater {
                model: 72
                Rectangle {
                    required property int index
                    readonly property bool on: fs.step === "done" || index < Math.round(fs.progress * 72 / 100)
                    width: 3; height: on ? 16 : 11; radius: 1.5
                    x: ring.width / 2 - width / 2; y: 0
                    color: on ? "#30d158" : (Theme.light ? "#33000000" : "#40ffffff")
                    Behavior on color { ColorAnimation { duration: 250 } }
                    Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                    transform: Rotation { origin.x: 1.5; origin.y: ring.height / 2; angle: index * 5 }
                }
            }
            Rectangle {
                id: circle
                anchors.centerIn: parent
                width: 206; height: 206; radius: 103
                color: Theme.light ? "#e4e4ea" : "#2b2e38"
                // кадр камеры (зеркально, лицо в центре) — круглая маска через вложенный скруглённый прямоугольник
                Image {
                    anchors.fill: parent
                    visible: fs.step === "scan"
                    source: fs.step === "scan" ? "file://" + fs.preview + "?" + fs.tick : ""
                    cache: false; asynchronous: false; smooth: true
                    fillMode: Image.PreserveAspectCrop
                }
                // большая иконка «лицо» до начала и после
                Item {
                    anchors.centerIn: parent
                    visible: fs.step !== "scan"
                    width: 96; height: 96
                    readonly property color ink: fs.step === "done" ? "#30d158" : fs.step === "error" ? "#ff9f0a" : Theme.accent
                    Repeater {
                        model: 4
                        Item {
                            required property int index
                            width: 30; height: 30
                            x: index % 2 === 0 ? 0 : 66; y: index < 2 ? 0 : 66
                            Rectangle { width: 30; height: 5; radius: 2.5; color: parent.parent.ink; y: index < 2 ? 0 : 25 }
                            Rectangle { width: 5; height: 30; radius: 2.5; color: parent.parent.ink; x: index % 2 === 0 ? 0 : 25 }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: fs.step === "done" ? "✓" : fs.step === "error" ? "!" : "☺"
                        color: parent.ink; font.pixelSize: fs.step === "done" ? 46 : 40; font.weight: Font.Bold
                    }
                }
            }
        }

        // ---------- тексты и кнопки ----------
        Column {
            anchors.top: ring.bottom; anchors.topMargin: 22
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 60
            spacing: 10
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: fs.step === "password" ? "Настройка Face ID"
                    : fs.step === "scan" ? fs.stage
                    : fs.step === "done" ? "Face ID настроен"
                    : "Не получилось"
                color: Theme.fg; font.family: Theme.font; font.pixelSize: 21; font.weight: Font.Bold
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: fs.step === "password" ? "Чтобы добавить лицо, введите пароль от компьютера. Снимки лица не сохраняются — только их цифровой отпечаток, и он не покидает этот компьютер."
                    : fs.step === "scan" ? (fs.hint !== "" ? fs.hint : "Шаг " + fs.stageNo + " из " + fs.stageCount)
                    : fs.step === "done" ? "Теперь экран блокировки и экран входа узнают вас по лицу. Пароль по-прежнему работает всегда."
                    : fs.err
                color: fs.step === "scan" && fs.hint === "Отлично" ? Theme.green : Theme.dim
                font.family: Theme.font; font.pixelSize: 13
            }
            Item { width: 1; height: 4 }
            Field {
                id: pw
                visible: fs.step === "password"
                anchors.horizontalCenter: parent.horizontalCenter
                width: 280; password: true; placeholder: "Пароль"
                onAccepted: fs.start()
            }
            Text {
                visible: fs.step === "password" && fs.err !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                text: fs.err; color: Theme.red; font.family: Theme.font; font.pixelSize: 12
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Btn { visible: fs.step === "password"; text: "Отмена"; onClicked: fs.close() }
                Btn { visible: fs.step === "password"; text: "Продолжить"; primary: true; onClicked: fs.start() }
                Btn { visible: fs.step === "scan"; text: "Отмена"; onClicked: fs.close() }
                Btn { visible: fs.step === "error"; text: "Закрыть"; onClicked: fs.close() }
                Btn { visible: fs.step === "error"; text: "Попробовать снова"; primary: true; onClicked: { fs.step = "password"; fs.err = ""; pw.forceActiveFocus() } }
                Btn { visible: fs.step === "done"; text: "Готово"; primary: true; onClicked: fs.close() }
            }
        }
    }
}
