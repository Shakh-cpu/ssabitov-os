// =====================================================================
//  Установка Ssabitov OS — графический мастер
//  Диск → пользователь → шифрование → проверка → установка → готово.
//  Саму установку делает ssabitov-install --auto (проверенный скрипт).
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Установка Ssabitov"
        w0: 980; h0: 660
        minimumSize: Qt.size(720, 560)
        bgColor: Theme.light ? "#f4f4f8" : "#10121a"
        cornerRad: 16

        Item {
            id: ins
            anchors.fill: parent
            property int step: 0                 // 0 привет, 1 диск, 2 пользователь, 3 защита, 4 проверка, 5 установка, 6 готово, 7 ошибка
            property var disks: []
            property bool disksLoading: true
            property string disk: ""
            property string fullName: "Ssabitov"
            property string userName: "ssabitov"
            property bool userTouched: false
            property string pass1: ""
            property string pass2: ""
            property string host: "ssabitov-pc"
            property bool encrypt: false
            property bool agree: false
            property int prog: 0
            property string progText: ""
            property string err: ""
            property bool uefi: true
            readonly property var steps: ["Добро пожаловать", "Диск", "Пользователь", "Защита", "Проверка", "Установка", "Готово"]
            readonly property var diskObj: disks.find(d => d.path === disk) || null
            readonly property string userErr: !/^[a-z_][a-z0-9_-]{0,30}$/.test(userName) ? "Только маленькие латинские буквы, цифры, - и _" : ""
            readonly property string passErr: pass1 === "" ? "Придумайте пароль" : pass1.indexOf(":") >= 0 ? "Без двоеточия, пожалуйста" : pass1 !== pass2 ? "Пароли не совпадают" : ""
            readonly property bool canNext: step === 1 ? (disk !== "" && diskObj && diskObj.bytes >= 12 * 1073741824)
                                          : step === 2 ? (userErr === "" && passErr === "" && fullName.trim() !== "")
                                          : step === 4 ? agree : true

            Component.onCompleted: {
                loadDisks()
                App.q("[ -d /sys/firmware/efi ] && echo uefi", o => ins.uefi = o[0] === "uefi")
            }
            function loadDisks() {
                disksLoading = true
                App.query(["/usr/local/bin/ssabitov-install", "--disks"], o => {
                    const r = []
                    for (const l of o) {
                        const p = l.split("\t")
                        if (p.length >= 4) r.push({ path: p[0], size: p[1], bytes: parseFloat(p[2]) || 0, model: p[3].trim(), tran: p[4] || "" })
                    }
                    ins.disks = r; ins.disksLoading = false
                    if (r.length === 1 && ins.disk === "") ins.disk = r[0].path
                })
            }
            function translit(s) {
                const m = { а: "a", б: "b", в: "v", г: "g", д: "d", е: "e", ё: "e", ж: "zh", з: "z", и: "i", й: "y", к: "k", л: "l", м: "m", н: "n", о: "o", п: "p", р: "r", с: "s", т: "t", у: "u", ф: "f", х: "h", ц: "ts", ч: "ch", ш: "sh", щ: "sch", ъ: "", ы: "y", ь: "", э: "e", ю: "yu", я: "ya", ә: "a", ғ: "g", қ: "k", ң: "n", ө: "o", ұ: "u", ү: "u", һ: "h", і: "i" }
                let o = ""
                for (const ch of s.toLowerCase()) o += m[ch] !== undefined ? m[ch] : ch
                o = o.replace(/[^a-z0-9_-]+/g, "").replace(/^[^a-z_]+/, "")
                return o.slice(0, 30) || "user"
            }
            function go(n) { step = Math.max(0, Math.min(6, n)) }
            function install() {
                step = 5; prog = 0; progText = "Подготовка…"; err = ""
                runner.environment = {
                    "I_DISK": disk, "I_FULL": fullName.trim(), "I_USER": userName, "I_HOST": host,
                    "I_ENC": encrypt ? "yes" : "no", "I_PASS": pass1
                }
                runner.done = false
                runner.running = true
            }
            Process {
                id: runner
                property bool done: false
                command: ["sh", "-c", 'printf "%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n" "$I_DISK" "$I_FULL" "$I_USER" "$I_HOST" "$I_ENC" "$I_PASS" | sudo -n /usr/local/bin/ssabitov-install --auto']
                stdout: SplitParser {
                    onRead: l => {
                        if (l.indexOf("PROGRESS ") === 0) { const p = l.split(" "); ins.prog = parseInt(p[1]) || ins.prog; ins.progText = p.slice(2).join(" ") }
                        else if (l === "DONE") { runner.done = true; ins.prog = 100; ins.step = 6 }
                        else if (l.indexOf("ERROR ") === 0) ins.err = l.slice(6)
                    }
                }
                stderr: SplitParser { onRead: l => { if (/password is required|a password|terminal is required/i.test(l)) ins.err = "Нет прав на установку (sudo). Запустите из live-режима Ssabitov." } }
                onExited: code => { if (!runner.done) { if (ins.err === "") ins.err = "Установка остановилась (код " + code + "). Журнал: /tmp/ssabitov-install.log"; ins.step = 7 } }
            }

            // ================= ВИД =================
            // левая колонка: шаги
            Rectangle {
                id: side
                width: 250; height: parent.height
                color: Theme.light ? "#e9e9f1" : "#161926"
                Column {
                    x: 24; y: 22; width: parent.width - 48; spacing: 6
                    Row {
                        spacing: 10
                        Image { source: "file:///usr/share/ssabitov/logo-app.svg"; sourceSize: Qt.size(84, 84); width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Ssabitov OS"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.Bold }
                            Text { text: "Установка на диск"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                        }
                    }
                    Item { width: 1; height: 22 }
                    Repeater {
                        model: ins.steps
                        Row {
                            required property string modelData
                            required property int index
                            readonly property bool cur: ins.step === index || (ins.step === 7 && index === 5)
                            readonly property bool past: ins.step > index && ins.step !== 7
                            spacing: 12; height: 40
                            Rectangle {
                                width: 26; height: 26; radius: 13; anchors.verticalCenter: parent.verticalCenter
                                color: parent.past ? Theme.green : parent.cur ? Theme.accent : "transparent"
                                border.color: parent.past || parent.cur ? "transparent" : Theme.stroke; border.width: 2
                                Behavior on color { ColorAnimation { duration: 250 } }
                                Text { anchors.centerIn: parent; text: parent.parent.past ? "✓" : (parent.parent.index + 1); color: parent.parent.past || parent.parent.cur ? "white" : Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData; color: parent.cur ? Theme.fg : Theme.dim; font.family: Theme.font; font.pixelSize: 14; font.weight: parent.cur ? Font.DemiBold : Font.Normal }
                        }
                    }
                }
                Text {
                    x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; width: parent.width - 48; wrapMode: Text.WordWrap
                    text: "Загрузка: " + (ins.uefi ? "UEFI · systemd-boot" : "BIOS · GRUB") + "\nПароль live-системы: 20110208"
                    color: Theme.faint; font.family: Theme.font; font.pixelSize: 11
                }
            }

            // правая часть
            Item {
                id: body
                anchors { left: side.right; right: parent.right; top: parent.top; bottom: nav.top; leftMargin: 36; rightMargin: 36; topMargin: 26 }

                // ---------- 0. Привет ----------
                Column {
                    visible: ins.step === 0
                    width: parent.width; spacing: 16
                    Text { text: "Добро пожаловать!"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 32; font.weight: Font.Black }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: "Ssabitov OS скопируется на диск компьютера вместе с интерфейсом, обоями, приложениями и настройками. После установки система загружается с диска — быстрее, чем с флешки, и всё сохраняется."; color: Theme.dim; font.family: Theme.font; font.pixelSize: 15; lineHeight: 1.25 }
                    Item { width: 1; height: 8 }
                    Grid {
                        columns: 2; spacing: 14; width: parent.width
                        Repeater {
                            model: [
                                ["refresh", "Быстро", "3–10 минут, без вопросов о разделах", "#0a84ff"],
                                ["lock", "Безопасно", "Шифрование диска и Face ID", "#30d158"],
                                ["grid", "Программы", "Ssabitov Store: Telegram, Steam, OBS…", "#bf5af2"],
                                ["gamepad", "Игры", "Игровой режим, Wine, MangoHud", "#ff375f"]
                            ]
                            Rectangle {
                                required property var modelData
                                width: (body.width - 14) / 2; height: 84; radius: 16; color: Theme.card
                                Rectangle {
                                    x: 16; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 12; color: modelData[3]
                                    Image { anchors.centerIn: parent; source: Theme.iconW(modelData[0]); sourceSize: Qt.size(44, 44); width: 22; height: 22 }
                                }
                                Column {
                                    x: 64; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 76
                                    Text { text: modelData[1]; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                                    Text { width: parent.width; wrapMode: Text.WordWrap; text: modelData[2]; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                                }
                            }
                        }
                    }
                }

                // ---------- 1. Диск ----------
                Column {
                    visible: ins.step === 1
                    width: parent.width; spacing: 12
                    Text { text: "Куда установить?"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: "Выберите диск. Флешка, с которой запущена система, в списке не показывается."; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 }
                    Text { visible: ins.disksLoading; text: "Поиск дисков…"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 }
                    Text { visible: !ins.disksLoading && ins.disks.length === 0; width: parent.width; wrapMode: Text.WordWrap; text: "Не найдено ни одного диска для установки. Подключите диск и нажмите «Обновить»."; color: Theme.orange; font.family: Theme.font; font.pixelSize: 14 }
                    Repeater {
                        model: ins.disks
                        Rectangle {
                            required property var modelData
                            readonly property bool sel: ins.disk === modelData.path
                            readonly property bool small: modelData.bytes < 12 * 1073741824
                            width: body.width; height: 76; radius: 16
                            color: sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : (dm.containsMouse ? Theme.cardHi : Theme.card)
                            border.color: sel ? Theme.accent : "transparent"; border.width: 2
                            opacity: small ? 0.5 : 1
                            // значок диска
                            Rectangle {
                                x: 16; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; radius: 12
                                gradient: Gradient { GradientStop { position: 0; color: "#8e8e93" } GradientStop { position: 1; color: "#5a5a60" } }
                                Rectangle { x: 9; y: 13; width: 28; height: 20; radius: 4; color: "#d0d0d6" }
                                Rectangle { x: 30; y: 27; width: 4; height: 4; radius: 2; color: Theme.green }
                            }
                            Column {
                                x: 76; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 200
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.model; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                                Text {
                                    text: modelData.path + " · " + ({ usb: "USB", sata: "SATA", nvme: "NVMe", ata: "ATA", mmc: "SD/eMMC" }[modelData.tran] || "диск") + (small ? " · слишком маленький (нужно от 12 ГБ)" : "")
                                    color: small ? Theme.orange : Theme.dim; font.family: Theme.font; font.pixelSize: 12
                                }
                            }
                            Text { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: modelData.size; color: Theme.fg; font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold }
                            MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; enabled: !parent.small; onClicked: ins.disk = modelData.path }
                        }
                    }
                    Row {
                        spacing: 10
                        Btn { text: "Обновить список"; onClicked: ins.loadDisks() }
                    }
                    Rectangle {
                        visible: ins.disk !== ""
                        width: parent.width; height: wt.height + 24; radius: 14; color: "#26ff453a"
                        Text { id: wt; x: 16; y: 12; width: parent.width - 32; wrapMode: Text.WordWrap; text: "⚠ Все данные на диске «" + (ins.diskObj ? ins.diskObj.model : "") + "» будут удалены. Сохраните нужные файлы заранее."; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13 }
                    }
                }

                // ---------- 2. Пользователь ----------
                Column {
                    visible: ins.step === 2
                    width: parent.width; spacing: 10
                    Text { text: "Кто будет пользоваться?"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                    Item { width: 1; height: 4 }
                    Text { text: "Ваше имя (на экране входа)"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    Field { id: fName; width: Math.min(420, parent.width); text: ins.fullName; onTextChanged: { ins.fullName = text; if (!ins.userTouched) ins.userName = ins.translit(text) } }
                    Text { text: "Имя пользователя (латиницей)"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    Field { id: fUser; width: Math.min(420, parent.width); text: ins.userName; onTextChanged: { if (text !== ins.userName) { ins.userTouched = true; ins.userName = text } } }
                    Text { visible: ins.userErr !== ""; text: ins.userErr; color: Theme.red; font.family: Theme.font; font.pixelSize: 12 }
                    Text { text: "Пароль"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    Field { width: Math.min(420, parent.width); password: true; placeholder: "Придумайте пароль"; onTextChanged: ins.pass1 = text }
                    Field { width: Math.min(420, parent.width); password: true; placeholder: "Повторите пароль"; onTextChanged: ins.pass2 = text }
                    Text { visible: ins.passErr !== "" && ins.pass2 !== ""; text: ins.passErr; color: Theme.red; font.family: Theme.font; font.pixelSize: 12 }
                    Text { text: "Имя компьютера"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    Field { width: Math.min(420, parent.width); text: ins.host; onTextChanged: ins.host = text.replace(/[^a-zA-Z0-9-]/g, "") }
                }

                // ---------- 3. Защита ----------
                Column {
                    visible: ins.step === 3
                    width: parent.width; spacing: 14
                    Text { text: "Защита данных"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                    Rectangle {
                        width: parent.width; height: 120; radius: 18; color: Theme.card
                        border.color: ins.encrypt ? Theme.green : "transparent"; border.width: 2
                        Rectangle {
                            x: 18; anchors.verticalCenter: parent.verticalCenter; width: 54; height: 54; radius: 15
                            gradient: Gradient { GradientStop { position: 0; color: "#4cd964" } GradientStop { position: 1; color: "#1f9e3d" } }
                            Image { anchors.centerIn: parent; source: Theme.iconW("lock"); sourceSize: Qt.size(56, 56); width: 28; height: 28 }
                        }
                        Column {
                            x: 88; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 180; spacing: 4
                            Text { text: "Зашифровать диск (LUKS2)"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Text { width: parent.width; wrapMode: Text.WordWrap; text: "Без пароля данные не прочитать, даже если украдут компьютер или вынут диск. Пароль спрашивается при каждом включении — тот же, что для входа."; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        Toggle { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; on: ins.encrypt; onToggled: ins.encrypt = !ins.encrypt }
                    }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: "На очень слабых компьютерах шифрование может немного замедлить работу с диском. Face ID для входа по лицу настраивается после установки: Настройки → Безопасность."; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
                }

                // ---------- 4. Проверка ----------
                Column {
                    visible: ins.step === 4
                    width: parent.width; spacing: 12
                    Text { text: "Всё верно?"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                    Rectangle {
                        width: parent.width; height: sumCol.height + 16; radius: 16; color: Theme.card
                        Column {
                            id: sumCol
                            y: 8; width: parent.width
                            Repeater {
                                model: [
                                    ["Диск", ins.diskObj ? ins.diskObj.model + " · " + ins.diskObj.size + " (" + ins.disk + ")" : "—", true],
                                    ["Имя", ins.fullName, false],
                                    ["Пользователь", ins.userName, false],
                                    ["Компьютер", ins.host || "ssabitov-pc", false],
                                    ["Шифрование", ins.encrypt ? "Включено (LUKS2)" : "Выключено", false],
                                    ["Загрузка", ins.uefi ? "UEFI" : "BIOS", false]
                                ]
                                Item {
                                    required property var modelData
                                    width: sumCol.width; height: 40
                                    Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 }
                                    Text { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.62; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: modelData[1]; color: modelData[2] ? Theme.red : Theme.fg; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 12
                        Rectangle {
                            width: 24; height: 24; radius: 7; anchors.verticalCenter: parent.verticalCenter
                            color: ins.agree ? Theme.red : "transparent"; border.color: ins.agree ? Theme.red : Theme.stroke; border.width: 2
                            Text { anchors.centerIn: parent; text: "✓"; color: "white"; visible: ins.agree; font.pixelSize: 14; font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; onClicked: ins.agree = !ins.agree }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; width: body.width - 40; wrapMode: Text.WordWrap
                            text: "Я понимаю, что все данные на выбранном диске будут удалены"
                            color: Theme.fg; font.family: Theme.font; font.pixelSize: 14
                            MouseArea { anchors.fill: parent; onClicked: ins.agree = !ins.agree }
                        }
                    }
                }

                // ---------- 5. Установка ----------
                Column {
                    visible: ins.step === 5
                    anchors.centerIn: parent
                    width: parent.width; spacing: 18
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 180; height: 180
                        // кольцо прогресса из 60 делений
                        Repeater {
                            model: 60
                            Rectangle {
                                required property int index
                                readonly property bool on: index < Math.round(ins.prog * 60 / 100)
                                width: 4; height: on ? 18 : 12; radius: 2
                                x: 88; y: 0
                                color: on ? Theme.accent : Theme.track
                                Behavior on color { ColorAnimation { duration: 300 } }
                                transform: Rotation { origin.x: 2; origin.y: 90; angle: index * 6 }
                            }
                        }
                        Text { anchors.centerIn: parent; text: ins.prog + "%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 36; font.weight: Font.Bold }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: ins.progText; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Не выключайте компьютер и не вынимайте флешку"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                }

                // ---------- 6. Готово ----------
                Column {
                    visible: ins.step === 6
                    anchors.centerIn: parent
                    width: parent.width; spacing: 14
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 96; height: 96; radius: 48; color: Theme.green
                        Text { anchors.centerIn: parent; text: "✓"; color: "white"; font.pixelSize: 52; font.weight: Font.Bold }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ssabitov OS установлена!"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        text: "Перезагрузите компьютер и выньте флешку, когда экран погаснет. Вход: " + ins.userName + (ins.encrypt ? ". При включении система спросит пароль шифрования." : ".")
                        color: Theme.dim; font.family: Theme.font; font.pixelSize: 14
                    }
                }

                // ---------- 7. Ошибка ----------
                Column {
                    visible: ins.step === 7
                    anchors.centerIn: parent
                    width: parent.width; spacing: 14
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 96; height: 96; radius: 48; color: Theme.red
                        Text { anchors.centerIn: parent; text: "!"; color: "white"; font.pixelSize: 52; font.weight: Font.Bold }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Установка не удалась"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 26; font.weight: Font.Bold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: ins.err; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
                }
            }

            // нижняя панель: Назад / Далее
            Item {
                id: nav
                anchors { left: side.right; right: parent.right; bottom: parent.bottom }
                height: 74
                Rectangle { width: parent.width; height: 1; color: Theme.sep }
                Btn {
                    visible: ins.step >= 1 && ins.step <= 4
                    x: 36; anchors.verticalCenter: parent.verticalCenter
                    text: "Назад"; onClicked: ins.go(ins.step - 1)
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 36; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Btn { visible: ins.step === 0; text: "Не сейчас"; onClicked: Qt.quit() }
                    Btn { visible: ins.step <= 3; text: ins.step === 0 ? "Начать" : "Далее"; primary: true; disabled: !ins.canNext; onClicked: ins.go(ins.step + 1) }
                    Btn { visible: ins.step === 4; text: "Стереть диск и установить"; danger: true; disabled: !ins.agree; onClicked: ins.install() }
                    Btn { visible: ins.step === 6; text: "Позже"; onClicked: Qt.quit() }
                    Btn { visible: ins.step === 6; text: "Перезагрузить"; primary: true; onClicked: App.run(["systemctl", "reboot"]) }
                    Btn { visible: ins.step === 7; text: "Журнал"; onClicked: App.run(["foot", "-T", "Журнал установки", "less", "+G", "/tmp/ssabitov-install.log"]) }
                    Btn { visible: ins.step === 7; text: "Попробовать снова"; primary: true; onClicked: { ins.agree = false; ins.go(4) } }
                }
            }
        }
    }
}
