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
    // Защитник Ssabitov
    property string miners: "?"        // on | off
    property string av: "?"            // дата базы | nodb | none
    property int quarantined: 0
    property string dns: "?"
    property bool scanning: false
    property string scanResult: ""
    property string rt: "?"            // on | lite | off | nodb
    property string lastScan: "never"
    property bool fullScanning: false
    property string fullResult: ""
    function refreshGuard() {
        Sys.root(["guard", "status"], out => {
            for (const l of out) {
                if (l.indexOf("miners ") === 0) pg.miners = l.slice(7)
                else if (l.indexOf("av ") === 0) pg.av = l.slice(3)
                else if (l.indexOf("quarantine ") === 0) pg.quarantined = parseInt(l.slice(11)) || 0
                else if (l.indexOf("rt ") === 0) pg.rt = l.slice(3)
                else if (l.indexOf("lastscan ") === 0) pg.lastScan = l.slice(9)
            }
        })
        Sys.root(["dns", "status"], out => pg.dns = out[0] || "?")
    }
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
        pg.refreshGuard()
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
        title: "Защитник Ssabitov"
        footer: "Работает тихо в фоне и почти не тратит ресурсы. Защитный DNS (Quad9) блокирует сайты с вирусами, фишингом и майнингом ещё до загрузки страницы. Антивирус ClamAV проверяет файлы в момент открытия (на компьютерах с ОЗУ от 5 ГБ) либо каждый скачанный файл и каждую флешку (на слабых — только когда свободно достаточно памяти). Незнакомый .exe проверяется перед запуском, раз в неделю идёт полная проверка. Эвристика и поиск нежелательных программ включены. Файрвол не выпускает программы к пулам майнинга. Найденные угрозы уходят в карантин (/var/lib/ssabitov/quarantine)." + (Sys.isLive ? " В live-режиме антивирусная база не скачивается." : "")
        SRow {
            first: true; icon: "dns"; iconBg: pg.dns === "on" ? "#30d158" : "#ff9f0a"; title: "Защитный DNS"
            sub: pg.dns === "on" ? "Опасные сайты блокируются, запросы зашифрованы" : (pg.dns === "off" ? "Выключен — обычный DNS провайдера" : "Проверка…")
            Toggle { on: pg.dns === "on"; onToggled: { if (pg.dns === "on") Sys.root(["dns", "off"]); else Sys.root(["dns", "on"], (o, c) => { if (c === 0) pg.dns = "on" }) } }
        }
        SRow {
            icon: "chip"; iconBg: pg.miners === "on" ? "#30d158" : "#ff9f0a"; title: "Защита от скрытых майнеров"
            sub: pg.miners === "on" ? "Программы-майнеры останавливаются сразу, файлы — в карантин" : (pg.miners === "off" ? "Выключена" : "Проверка…")
            Toggle { on: pg.miners === "on"; onToggled: { if (pg.miners === "on") Sys.root(["guard", "off"]); else Sys.root(["guard", "on"], (o, c) => { if (c === 0) pg.miners = "on" }) } }
        }
        SRow {
            icon: "shield"; iconBg: (pg.av !== "nodb" && pg.av !== "none" && pg.av !== "?") ? "#30d158" : "#ff9f0a"; title: "Антивирус (ClamAV)"
            sub: pg.av === "none" ? "ClamAV не установлен" : pg.av === "nodb" ? (Sys.isLive ? "В live-режиме база не загружается" : "База ещё не скачана — скачается сама (около 300 МБ, один раз)") : pg.av === "?" ? "Проверка…" : "База вирусов от " + pg.av + (pg.quarantined > 0 ? " · в карантине: " + pg.quarantined : "")
            Btn { visible: pg.av === "nodb" && !Sys.isLive; text: "Скачать базу"; onClicked: Sys.root(["avupdate"], (o, c) => { if (c === 0) pg.refreshGuard() }) }
        }
        SRow {
            icon: "shield"; iconBg: pg.rt === "on" ? "#30d158" : "#ff9f0a"; title: "Защита в реальном времени"
            sub: pg.rt === "on" ? "Каждый файл проверяется в момент открытия — заражённый открыть нельзя"
                : pg.rt === "lite" ? "Лёгкий режим: проверяются новые загрузки и флешки. Полная защита включается при ОЗУ от 5 ГБ"
                : pg.rt === "off" ? "Выключена"
                : pg.rt === "nodb" ? (Sys.isLive ? "В live-режиме не работает" : "Включится сама, когда скачается база вирусов")
                : "Проверка…"
            Toggle { visible: pg.rt === "on" || pg.rt === "off"; on: pg.rt === "on"; onToggled: { const n = pg.rt === "on" ? "off" : "on"; Sys.root(["guard", "rt", n], (o, c) => { pg.refreshGuard() }) } }
        }
        SRow {
            icon: "search"; iconBg: "#0a84ff"; title: "Полная проверка компьютера"
            sub: pg.fullScanning ? "Идёт проверка в фоне… можно пользоваться компьютером" : (pg.fullResult !== "" ? pg.fullResult : (pg.lastScan !== "never" && pg.lastScan !== "" ? "Последняя проверка: " + pg.lastScan + " · автоматически раз в неделю ночью" : "Домашние папки, программы и временные файлы · автоматически раз в неделю ночью"))
            Btn {
                text: pg.fullScanning ? "Проверяю…" : "Проверить всё"
                enabled: !pg.fullScanning && pg.av !== "nodb" && pg.av !== "none" && pg.av !== "?"
                onClicked: {
                    pg.fullScanning = true; pg.fullResult = ""
                    Sys.root(["guard", "fullscan"], (out, c) => {
                        pg.fullScanning = false
                        let n = 0, bad = 0
                        for (const l of out) { const p = l.split(" "); if (p[0] === "DONE") { n = parseInt(p[1]) || 0; bad = parseInt(p[2]) || 0 } }
                        pg.fullResult = bad > 0 ? "Найдено угроз: " + bad + " — файлы в карантине" : "Проверено файлов: " + n + " — угроз нет ✓"
                        pg.refreshGuard()
                    })
                }
            }
        }
        SRow {
            visible: pg.quarantined > 0
            icon: "lock"; iconBg: "#ff453a"; title: "Карантин"
            sub: "Файлов: " + pg.quarantined + " — они заблокированы и не могут навредить"
            Btn { text: "Очистить"; onClicked: Sys.root(["guard", "qclear"], (o, c) => pg.refreshGuard()) }
        }
        SRow {
            icon: "search"; iconBg: "#0a84ff"; title: "Проверить «Загрузки» и «Рабочий стол»"
            sub: pg.scanning ? "Идёт проверка… это может занять несколько минут" : (pg.scanResult !== "" ? pg.scanResult : "Проверка всех файлов антивирусом прямо сейчас")
            Btn {
                text: pg.scanning ? "Проверяю…" : "Проверить"
                enabled: !pg.scanning && pg.av !== "nodb" && pg.av !== "none"
                onClicked: {
                    pg.scanning = true; pg.scanResult = ""
                    Sys.root(["scan-downloads"], (out, c) => {
                        pg.scanning = false
                        let n = 0, bad = 0
                        for (const l of out) { const p = l.split(" "); if (p[0] === "DONE") { n += parseInt(p[1]) || 0; bad += parseInt(p[2]) || 0 } }
                        pg.scanResult = bad > 0 ? "Найдено угроз: " + bad + " — файлы в карантине" : "Проверено файлов: " + n + " — угроз нет ✓"
                        pg.refreshGuard()
                    })
                }
            }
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
