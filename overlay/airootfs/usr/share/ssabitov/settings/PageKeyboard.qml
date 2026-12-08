import QtQuick

Page {
    id: pg
    title: "Клавиатура"
    subtitle: "Скорость повтора клавиш и Num Lock"
    function apply() {
        Sys.sway("keyboard", ["input type:keyboard repeat_delay " + Sys.get("repeatDelay", 300), "input type:keyboard repeat_rate " + Sys.get("repeatRate", 35), "input type:keyboard xkb_numlock " + (Sys.get("numlock", true) ? "enabled" : "disabled")])
    }
    Group {
        title: "Повтор клавиш"
        SRow {
            first: true; icon: "keyboard"; iconBg: "#8e8e93"; title: "Задержка перед повтором"; sub: Sys.get("repeatDelay", 300) + " мс"
            SSlider { width: 260; value: (Sys.get("repeatDelay", 300) - 150) / 8.5; onReleased: v => { Sys.set("repeatDelay", Math.round(150 + v * 8.5)); pg.apply() } }
        }
        SRow {
            title: "Скорость повтора"; sub: Sys.get("repeatRate", 35) + " в секунду"
            SSlider { width: 260; value: (Sys.get("repeatRate", 35) - 10) / 0.5; onReleased: v => { Sys.set("repeatRate", Math.round(10 + v * 0.5)); pg.apply() } }
        }
        SRow { title: "Проверка"; Field { width: 260; placeholder: "Зажмите любую клавишу" } }
    }
    Group {
        SRow { first: true; title: "Включать Num Lock при входе"; Toggle { on: Sys.get("numlock", true); onToggled: { Sys.set("numlock", !Sys.get("numlock", true)); pg.apply() } } }
        SRow { title: "Раскладки и переключение языка"; sub: "Раздел «Язык и регион»"; clickable: true; chevron: true; onClicked: Sys.page = "lang" }
        SRow { title: "Горячие клавиши"; clickable: true; chevron: true; onClicked: Sys.page = "shortcuts" }
    }
}
