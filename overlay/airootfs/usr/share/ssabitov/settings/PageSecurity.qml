import QtQuick

Page {
    id: pg
    title: "Безопасность"
    subtitle: "Файрвол, шифрование и блокировка"
    property string fw: "?"
    property bool crypt: false
    property bool sandbox: false
    property string au: "?"
    readonly property int score: (crypt ? 1 : 0) + (fw === "on" ? 1 : 0) + (sandbox ? 1 : 0) + (au === "on" ? 1 : 0)
    Component.onCompleted: {
        Sys.q("command -v bwrap >/dev/null && [ -x /usr/local/bin/ssabitov-run ] && echo yes", out => pg.sandbox = out[0] === "yes")
        if (!Sys.isLive) Sys.root(["autoupdate", "status"], out => pg.au = out[0] || "?")
        Sys.root(["firewall", "status"], out => pg.fw = (out[0] || "?"))
        Sys.q("lsblk -no TYPE | grep -q crypt && echo yes", out => pg.crypt = out[0] === "yes")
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
        title: "Данные"
        SRow {
            first: true; icon: "lock"; iconBg: pg.crypt ? "#30d158" : "#8e8e93"; title: "Шифрование диска"
            sub: pg.crypt ? "Включено — без пароля данные не прочитать" : (Sys.isLive ? "Можно включить при установке на диск" : "Не включено (включается при установке системы)")
        }
    }
    Group {
        title: "Блокировка"
        SRow { first: true; title: "Блокировать при закрытии крышки"; Toggle { on: Sys.get("lockOnLid", true); onToggled: Sys.set("lockOnLid", !Sys.get("lockOnLid", true)) } }
        SRow { title: "Автоблокировка"; sub: "Настраивается в разделе «Аккумулятор и питание»"; clickable: true; chevron: true; onClicked: Sys.page = "energy" }
        SRow { title: "Заблокировать сейчас"; sub: "Также: Super+L или Ctrl+Alt+Del"; Btn { text: "Заблокировать"; onClicked: Sys.run(["ssabitov-shell", "lock"]) } }
    }
}
