import QtQuick

Page {
    id: pg
    title: "Мышь и тачпад"
    subtitle: "Скорость указателя, прокрутка, касания и размер курсора"
    function apply() {
        Sys.sway("pointer", [
            "input type:pointer accel_speed " + Sys.get("mouseSpeed", 0).toFixed(2),
            "input type:pointer natural_scroll " + (Sys.get("mouseNatural", false) ? "enabled" : "disabled"),
            "input type:pointer left_handed " + (Sys.get("leftHanded", false) ? "enabled" : "disabled"),
            "input type:touchpad accel_speed " + Sys.get("touchSpeed", 0).toFixed(2),
            "input type:touchpad natural_scroll " + (Sys.get("touchNatural", true) ? "enabled" : "disabled"),
            "input type:touchpad tap " + (Sys.get("tap", true) ? "enabled" : "disabled"),
            "input type:touchpad dwt " + (Sys.get("dwt", true) ? "enabled" : "disabled"),
            "seat * xcursor_theme Ssabitov " + Sys.get("cursorSize", 24)
        ])
    }
    function flip(k, d) { Sys.set(k, !Sys.get(k, d)); Qt.callLater(apply) }
    Group {
        title: "Мышь"
        SRow {
            first: true; icon: "mouse"; iconBg: "#8e8e93"; title: "Скорость указателя"
            SSlider { width: 260; value: (Sys.get("mouseSpeed", 0) + 1) * 50; onReleased: v => { Sys.set("mouseSpeed", v / 50 - 1); Qt.callLater(pg.apply) } }
        }
        SRow { title: "Естественная прокрутка"; sub: "Содержимое движется за пальцем, как на телефоне"; Toggle { on: Sys.get("mouseNatural", false); onToggled: pg.flip("mouseNatural", false) } }
        SRow { title: "Для левши"; sub: "Поменять левую и правую кнопки"; Toggle { on: Sys.get("leftHanded", false); onToggled: pg.flip("leftHanded", false) } }
    }
    Group {
        title: "Тачпад"
        SRow {
            first: true; title: "Скорость указателя"
            SSlider { width: 260; value: (Sys.get("touchSpeed", 0) + 1) * 50; onReleased: v => { Sys.set("touchSpeed", v / 50 - 1); Qt.callLater(pg.apply) } }
        }
        SRow { title: "Нажатие касанием"; Toggle { on: Sys.get("tap", true); onToggled: pg.flip("tap", true) } }
        SRow { title: "Естественная прокрутка"; Toggle { on: Sys.get("touchNatural", true); onToggled: pg.flip("touchNatural", true) } }
        SRow { title: "Отключать при наборе текста"; Toggle { on: Sys.get("dwt", true); onToggled: pg.flip("dwt", true) } }
    }
    Group {
        title: "Курсор"
        SRow {
            first: true; title: "Размер курсора"
            Seg {
                model: ["Обычный", "Крупный", "Очень крупный"]
                current: [24, 32, 48].indexOf(Sys.get("cursorSize", 24))
                onPicked: i => {
                    const s = [24, 32, 48][i]; Sys.set("cursorSize", s); Qt.callLater(pg.apply)
                    Sys.sh("for f in \"$HOME/.config/gtk-3.0/settings.ini\" \"$HOME/.config/gtk-4.0/settings.ini\"; do sed -i 's/^gtk-cursor-theme-size=.*/gtk-cursor-theme-size=" + s + "/' \"$f\"; done")
                }
            }
        }
    }
}
