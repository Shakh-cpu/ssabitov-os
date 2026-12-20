import QtQuick

Page {
    id: pg
    title: "Игры"
    subtitle: "Производительность, счётчик FPS, Steam и Windows-игры"
    property bool steam: false
    property bool gamemode: false
    property bool mangohud: false
    property string gpu: ""
    property string gov: ""
    Component.onCompleted: {
        Sys.q("command -v steam >/dev/null && echo S; command -v gamemoded >/dev/null && echo G; command -v mangohud >/dev/null && echo M; grep -q MANGOHUD=1 \"$HOME/.config/environment.d/90-ssabitov-games.conf\" 2>/dev/null && echo H; cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null; lspci 2>/dev/null | grep -m1 -iE 'vga|3d' | sed 's/.*: //'", out => {
            pg.steam = out.indexOf("S") !== -1; pg.gamemode = out.indexOf("G") !== -1; pg.mangohud = out.indexOf("H") !== -1
            pg.gov = out.find(l => ["performance", "powersave", "schedutil", "ondemand"].indexOf(l) !== -1) || ""
            pg.gpu = out[out.length - 1] || ""
        })
    }
    Group {
        title: "Игровой режим"
        footer: "Одна кнопка: процессор на максимум (performance), фоновые обновления на паузу, без анимаций и уведомлений, видеообои на паузу; программы и игры из Launchpad запускаются через GameMode с MangoHud. Также: Win+G или плитка в Пункте управления. После выключения всё возвращается как было."
        SRow {
            first: true; icon: "gamepad"; iconBg: "#ff375f"; title: "Игровой режим"
            sub: Sys.get("gameMode", false) ? "Включён — максимум FPS" : "Выключен"
            Toggle { on: Sys.get("gameMode", false); onToggled: Sys.run(["ssabitov-shell", "gamemode", Sys.get("gameMode", false) ? "off" : "on"]) }
        }
    }
    Group {
        title: "Производительность"
        SRow {
            first: true; icon: "gamepad"; iconBg: "#ff375f"; title: "Максимальная частота процессора"
            sub: "Процессор всегда работает на полной скорости — больше FPS, но выше нагрев" + (pg.gov !== "" ? " · сейчас: " + pg.gov : "")
            Toggle { on: pg.gov === "performance"; onToggled: { const g = pg.gov === "performance" ? "schedutil" : "performance"; Sys.root(["governor", g], (o, c) => { if (c === 0) pg.gov = g }) } }
        }
        SRow {
            title: "Игровой режим (GameMode)"; sub: pg.gamemode ? "Установлен. В Steam добавьте в параметры запуска: gamemoderun %command%" : "Не установлен"
            Btn { visible: !pg.gamemode; text: "Установить"; onClicked: Sys.terminal("sudo pacman -S --needed gamemode") }
        }
        SRow {
            title: "Не беспокоить в играх"; sub: "Уведомления не появятся поверх полноэкранной игры"
            Toggle { on: Sys.get("gameDnd", true); onToggled: Sys.set("gameDnd", !Sys.get("gameDnd", true)) }
        }
    }
    Group {
        title: "Счётчик FPS"
        footer: "MangoHud показывает FPS, загрузку процессора и видеокарты в углу игры. Включается для новых запусков после выхода и входа."
        SRow {
            first: true; title: "Показывать FPS в играх (MangoHud)"
            Toggle {
                on: pg.mangohud
                onToggled: {
                    pg.mangohud = !pg.mangohud
                    Sys.sh(pg.mangohud ? 'mkdir -p "$HOME/.config/environment.d" && echo MANGOHUD=1 > "$HOME/.config/environment.d/90-ssabitov-games.conf"' : 'rm -f "$HOME/.config/environment.d/90-ssabitov-games.conf"')
                }
            }
        }
    }
    Group {
        title: "Игровые платформы"
        SRow {
            first: true; icon: "gamepad"; iconBg: "#1b2838"; title: "Steam"; sub: pg.steam ? "Установлен · Proton запускает Windows-игры" : "Магазин игр со встроенным Proton для Windows-игр"
            Btn { visible: !pg.steam; text: "Установить из Store"; primary: true; onClicked: Sys.run(["ssabitov-store"]) }
            Btn { visible: pg.steam; text: "Открыть"; onClicked: Sys.run(["steam"]) }
        }
        SRow { title: "Windows-игры и программы (.exe)"; sub: "Открываются через Wine двойным кликом. Настройка Wine:"; Btn { text: "Настроить Wine"; onClicked: Sys.run(["winecfg"]) } }
        SRow { title: "Проверить игру на совместимость"; sub: "ProtonDB — какие игры работают на Linux"; Btn { text: "Открыть сайт"; onClicked: Sys.run(["ssabitov-browser", "https://www.protondb.com"]) } }
    }
    Group {
        title: "Видеокарта"
        SRow { first: true; title: pg.gpu || "—"; sub: "Драйверы Mesa/Vulkan уже установлены" }
    }
}
