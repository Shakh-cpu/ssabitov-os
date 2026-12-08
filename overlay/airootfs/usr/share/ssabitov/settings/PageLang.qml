import QtQuick

Page {
    id: pg
    title: "Язык и регион"
    subtitle: "Язык системы и раскладки клавиатуры"
    property string lang: ""
    property var layouts: Sys.get("layouts", ["us", "ru"])
    readonly property var allLayouts: [["us", "English (US)"], ["ru", "Русский"], ["kz", "Қазақша"], ["ua", "Українська"], ["de", "Deutsch"], ["tr", "Türkçe"]]
    readonly property var combos: [["grp:alt_shift_toggle", "Shift + Alt"], ["grp:ctrl_shift_toggle", "Ctrl + Shift"], ["grp:win_space_toggle", "Win + Пробел"], ["grp:caps_toggle", "Caps Lock"]]
    Component.onCompleted: Sys.q("sed -n 's/^LANG=//p' /etc/locale.conf", out => pg.lang = out[0] || "ru_RU.UTF-8")
    function applyLayouts() {
        Sys.set("layouts", layouts)
        Sys.sway("keyboard-layout", ['input type:keyboard xkb_layout "' + layouts.join(",") + '"', 'input type:keyboard xkb_options "' + Sys.get("layoutSwitch", "grp:alt_shift_toggle") + '"'])
    }

    Group {
        title: "Язык системы"
        footer: "Меняет язык программ и системных сообщений. Полностью применится после выхода и входа."
        SRow {
            first: true; icon: "globe"; iconBg: "#0a84ff"; title: "Язык"
            Seg {
                model: ["Русский", "English"]
                current: pg.lang.indexOf("en_") === 0 ? 1 : 0
                onPicked: i => Sys.root(["locale", i === 1 ? "en" : "ru"], (o, c) => { if (c === 0) { pg.lang = i === 1 ? "en_US.UTF-8" : "ru_RU.UTF-8"; Sys.toast("Язык изменён. Выйдите и войдите снова.") } })
            }
        }
    }
    Group {
        title: "Раскладки клавиатуры"
        footer: "Включите нужные языки ввода. Порядок переключения — сверху вниз."
        Repeater {
            model: pg.allLayouts
            SRow {
                required property var modelData
                required property int index
                first: index === 0
                title: modelData[1]
                Toggle {
                    on: pg.layouts.indexOf(modelData[0]) !== -1
                    disabled: on && pg.layouts.length === 1
                    onToggled: {
                        let l = pg.layouts.slice(), i = l.indexOf(modelData[0])
                        if (i === -1) l.push(modelData[0]); else if (l.length > 1) l.splice(i, 1)
                        pg.layouts = l; pg.applyLayouts()
                    }
                }
            }
        }
        SRow {
            title: "Переключение языка"
            Pick {
                width: 170; model: pg.combos.map(c => c[1])
                current: Math.max(0, pg.combos.map(c => c[0]).indexOf(Sys.get("layoutSwitch", "grp:alt_shift_toggle")))
                onPicked: i => { Sys.set("layoutSwitch", pg.combos[i][0]); pg.applyLayouts() }
            }
        }
    }
    Group {
        title: "Проверка"
        SRow { first: true; title: "Попробуйте напечатать"; Field { width: 300; placeholder: "Привет / Hello / Сәлем" } }
    }
}
