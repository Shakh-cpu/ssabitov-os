import QtQuick

Page {
    id: pg
    title: "Безопасность"
    subtitle: "Face ID, шифрование, файрвол и блокировка"
    property string fw: "?"
    property bool crypt: false
    property bool sandbox: false
    property string au: "?"
    property string face: "?"          // ? | none | enrolled
    property int faceN: 0
    property bool camera: false
    property var luks: []              // зашифрованные разделы
    function refreshFace() {
        Sys.q("ssabitov-face status", out => {
            pg.face = "none"; pg.camera = false
            for (const l of out) {
                if (l.indexOf("enrolled") === 0) { pg.face = "enrolled"; pg.faceN = parseInt(l.split(" ")[1]) || 0 }
                if (l === "camera yes") pg.camera = true
            }
        })
    }
    readonly property int score: (crypt ? 1 : 0) + (fw === "on" ? 1 : 0) + (sandbox ? 1 : 0) + (au === "on" ? 1 : 0)
    Component.onCompleted: {
        Sys.q("command -v bwrap >/dev/null && [ -x /usr/local/bin/ssabitov-run ] && echo yes", out => pg.sandbox = out[0] === "yes")
        if (!Sys.isLive) Sys.root(["autoupdate", "status"], out => pg.au = out[0] || "?")
        Sys.root(["firewall", "status"], out => pg.fw = (out[0] || "?"))
        Sys.q("lsblk -no TYPE | grep -q crypt && echo yes", out => pg.crypt = out[0] === "yes")
        Sys.q("lsblk -prno NAME,FSTYPE,SIZE | awk '$2==\"crypto_LUKS\"{print $1\" \"$3}'", out => pg.luks = out.filter(x => x !== ""))
        pg.refreshFace()
    }
    Group {
        title: "Состояние защиты"
        footer: Sys.isLive ? "Это live-режим: шифрование и автообновления появятся после установки на диск." : ""
        SRow {
            first: true; icon: "lock"; iconBg: pg.crypt ? "#30d158" : "#ff9f0a"; title: "Шифрование диска"
            sub: pg.crypt ? "Включено (LUKS2) — без пароля данные не прочитать" : "Выключено — включается при установке системы"
            Text { text: pg.crypt ? "✓" : "—"; color: pg.crypt ? Theme.green : Theme.orange; font.pixelSize: 18; font.weight: Font.Bold }
        }
        SRow {
            icon: "shield"; iconBg: pg.fw === "on" ? "#30d158" : "#ff453a"; title: "Файрвол «всё закрыто»"
            sub: pg.fw === "on" ? "Входящие подключения закрыты" : "Выключен"
            Text { text: pg.fw === "on" ? "✓" : "!"; color: pg.fw === "on" ? Theme.green : Theme.red; font.pixelSize: 18; font.weight: Font.Bold }
        }
        SRow {
            icon: "grid"; iconBg: pg.sandbox ? "#30d158" : "#ff453a"; title: "Песочница приложений и .exe"
            sub: pg.sandbox ? "Каждое приложение изолировано (bubblewrap + seccomp)" : "Компоненты песочницы не найдены"
            Text { text: pg.sandbox ? "✓" : "!"; color: pg.sandbox ? Theme.green : Theme.red; font.pixelSize: 18; font.weight: Font.Bold }
        }
        SRow {
            icon: "refresh"; iconBg: pg.au === "on" ? "#30d158" : "#ff9f0a"; title: "Автообновления безопасности"
            sub: Sys.isLive ? "Доступно после установки" : (pg.au === "on" ? "Раз в сутки, в фоне" : "Выключены")
            Text { text: pg.au === "on" ? "✓" : "—"; color: pg.au === "on" ? Theme.green : Theme.orange; font.pixelSize: 18; font.weight: Font.Bold }
            clickable: true; onClicked: Sys.page = "updates"
        }
    }
    Group {
        title: "Face ID"
        footer: "Вход и разблокировка по лицу через веб-камеру. Распознавание работает полностью на этом компьютере (нейросети YuNet и SFace): снимки лица не сохраняются — только цифровой отпечаток в /var/lib/ssabitov/face, и он никуда не отправляется. Как и у других систем без инфракрасной камеры, очень похожая фотография теоретически может обмануть распознавание — для важных данных пароль надёжнее. Пароль работает всегда." + (Sys.isLive ? " В live-режиме лицо хранится до перезагрузки." : "")
        SRow {
            first: true; icon: "user"; iconBg: pg.face === "enrolled" ? "#30d158" : "#0a84ff"
            title: "Вход по лицу (Face ID)"
            sub: pg.face === "?" ? "Проверка…"
                : !pg.camera && pg.face !== "enrolled" ? "Камера не найдена — подключите веб-камеру"
                : pg.face === "enrolled" ? "Включён" + (pg.faceN > 0 ? " · " + pg.faceN + " ракурсов лица" : "")
                : "Выключен — включите и добавьте своё лицо (нужен пароль)"
            Toggle {
                on: pg.face === "enrolled"
                disabled: pg.face === "?" || (!pg.camera && pg.face !== "enrolled")
                onToggled: {
                    if (pg.face === "enrolled") Sys.query(["sudo", "-n", "/usr/local/bin/ssabitov-face", "remove"], (o, c) => { pg.refreshFace(); Sys.toast(c === 0 ? "Лицо удалено, Face ID выключен" : "Не удалось удалить лицо") })
                    else if (Sys.faceSetup) Sys.faceSetup.open(ok => pg.refreshFace())
                }
            }
        }
        SRow {
            visible: pg.face === "enrolled"
            title: "Разблокировать экран по лицу"; sub: "На экране блокировки камера включается, когда вы нажимаете клавишу или двигаете мышь"
            Toggle { on: Sys.get("faceUnlock", true); onToggled: Sys.set("faceUnlock", !Sys.get("faceUnlock", true)) }
        }
        SRow {
            visible: pg.face === "enrolled"
            title: "Входить в систему по лицу"; sub: "Экран входа после включения компьютера"
            Toggle { on: Sys.get("faceLogin", true); onToggled: Sys.set("faceLogin", !Sys.get("faceLogin", true)) }
        }
        SRow {
            visible: pg.face === "enrolled"
            title: "Лицо изменилось (очки, борода)?"; sub: "Отсканируйте лицо заново — старый отпечаток заменится"
            Btn { text: "Сканировать заново"; onClicked: if (Sys.faceSetup) Sys.faceSetup.open(ok => pg.refreshFace()) }
        }
    }
    Group {
        title: "Шифрование диска"
        footer: pg.crypt
            ? "Диск зашифрован LUKS2 (AES-XTS). Без пароля, который спрашивается при включении, данные не прочитать — даже если вынуть диск."
            : "Шифрование включается при установке системы на диск: в установщике переключатель «Зашифровать диск». Зашифровать уже работающий системный диск «на лету» нельзя без риска потерять данные — поэтому Ssabitov делает это только при установке."
        SRow {
            first: true; icon: "lock"; iconBg: pg.crypt ? "#30d158" : "#ff9f0a"
            title: "Шифрование диска"
            sub: pg.crypt ? "Включено — LUKS2" + (pg.luks.length > 0 ? " · " + pg.luks[0] : "") : (Sys.isLive ? "Live-режим — включите при установке" : "Выключено")
            Toggle {
                on: pg.crypt
                onToggled: {
                    if (pg.crypt) Sys.toast("Чтобы выключить шифрование, систему нужно переустановить без него")
                    else if (Sys.isLive) Sys.run(["ssabitov-installer"])
                    else Sys.toast("Шифрование включается при установке системы (переключатель в установщике)")
                }
            }
        }
        SRow {
            visible: pg.crypt && pg.luks.length > 0
            title: "Пароль шифрования"; sub: "Спрашивается при включении компьютера"
            Btn { text: "Сменить…"; onClicked: Sys.terminal("echo '  Смена пароля шифрования диска " + pg.luks[0].split(" ")[0] + "'; echo '  Сначала — пароль администратора, затем старый и новый пароль диска.'; echo; sudo cryptsetup luksChangeKey " + pg.luks[0].split(" ")[0] + " && echo '  Пароль шифрования изменён'") }
        }
        SRow {
            visible: Sys.isLive
            title: "Установить Ssabitov с шифрованием"; sub: "Откроется установщик — включите «Зашифровать диск»"
            Btn { text: "Открыть установщик"; primary: true; onClicked: Sys.run(["ssabitov-installer"]) }
        }
    }
    Group {
        title: "Песочница приложений"
        footer: "Каждое встроенное приложение работает в своей изолированной среде (bubblewrap + seccomp + отдельный Wayland-сокет без доступа к снимкам экрана и чужому вводу). Даже если в приложении найдут уязвимость, оно не доберётся до остальной системы. Windows-программы (.exe) тоже запускаются в песочнице и видят только свою папку, «Загрузки» и диск C: Wine."
        Repeater {
            model: [["Файлы", "домашняя папка, без сети; настройки и ключи — только чтение"], ["Фото и видео, Музыка", "файлы только для чтения, без сети"], ["Погода", "только интернет, без доступа к файлам"], ["Калькулятор, Заметки, Часы", "без сети и без доступа к файлам"], ["Мониторинг системы", "видит процессы, без сети и файлов"], ["Windows-программы (.exe)", "своя папка, «Загрузки» и диск C: Wine"]]
            SRow {
                required property var modelData
                required property int index
                first: index === 0; icon: index === 0 ? "shield" : ""; iconBg: "#30d158"
                title: modelData[0]; sub: modelData[1]
                Text { text: "✓ изолировано"; color: Theme.green; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
        }
    }
    Group {
        title: "Защита от сети"
        footer: "Файрвол закрывает все входящие подключения. Программы на компьютере по-прежнему выходят в интернет."
        SRow {
            first: true; icon: "shield"; iconBg: pg.fw === "on" ? "#30d158" : "#ff453a"; title: "Файрвол"
            sub: pg.fw === "on" ? "Включён — входящие подключения закрыты" : (pg.fw === "off" ? "Выключен — рекомендуем включить" : "Проверка…")
            Toggle { on: pg.fw === "on"; onToggled: { const n = pg.fw === "on" ? "off" : "on"; Sys.root(["firewall", n], (o, c) => { if (c === 0) pg.fw = n }) } }
        }
    }
    Group {
        title: "Блокировка"
        SRow { first: true; title: "Блокировать при закрытии крышки"; Toggle { on: Sys.get("lockOnLid", true); onToggled: Sys.set("lockOnLid", !Sys.get("lockOnLid", true)) } }
        SRow { title: "Автоблокировка"; sub: "Настраивается в разделе «Аккумулятор и питание»"; clickable: true; chevron: true; onClicked: Sys.page = "energy" }
        SRow { title: "Заблокировать сейчас"; sub: "Также: Super+L или Ctrl+Alt+Del"; Btn { text: "Заблокировать"; onClicked: Sys.run(["ssabitov-shell", "lock"]) } }
    }
}
