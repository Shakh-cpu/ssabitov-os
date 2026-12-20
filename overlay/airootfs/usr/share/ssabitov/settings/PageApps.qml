import QtQuick

Page {
    id: pg
    title: "Программы"
    subtitle: "Установленные приложения: открыть, удалить или установить новые"
    property var apps: []
    property string filter: ""
    function refresh() {
        Sys.query(["ssabitov-defaults", "apps"], out => pg.apps = out.map(l => l.split("\t")).filter(a => a.length >= 4).sort((a, b) => a[1].localeCompare(b[1])))
    }
    Component.onCompleted: refresh()
    readonly property var shown: apps.filter(a => filter === "" || a[1].toLowerCase().indexOf(filter.toLowerCase()) !== -1)
    Group {
        title: "Ssabitov Store"
        SRow {
            first: true; icon: "grid"; iconBg: "#bf5af2"; title: "Магазин программ"
            sub: "Telegram, Discord, Steam, OBS, VS Code и тысячи других — установка в один клик"
            Btn { text: "Открыть Store"; primary: true; onClicked: Sys.run(["ssabitov-store"]) }
        }
        SRow { title: "Обновления программ"; Btn { text: "Проверить"; onClicked: Sys.run(["ssabitov-store", "updates"]) } }
    }
    Group {
        title: "Установить пакет по имени"
        footer: "Введите название пакета из репозитория Arch Linux (например: telegram-desktop, vlc, gimp, libreoffice-fresh, obs-studio). Откроется окно установки."
        SRow {
            first: true; icon: "grid"; iconBg: "#5e5ce6"; title: "Название пакета"
            Field { id: pkg; width: 220; placeholder: "vlc"; onAccepted: inst.clicked() }
            Btn { id: inst; text: "Установить"; primary: true; disabled: !/^[a-z0-9@._+-]+$/.test(pkg.text); onClicked: Sys.terminal("sudo pacman -S --needed " + pkg.text) }
        }
    }
    Group {
        title: "Установлено · " + pg.apps.length
        SRow { first: true; title: "Поиск"; Field { width: 260; placeholder: "Название программы"; onTextChanged: pg.filter = text } }
        Repeater {
            model: pg.shown
            SRow {
                id: a
                required property var modelData
                title: modelData[1]
                sub: modelData[3] !== "-" ? modelData[3] : ""
                AppIcon { size: 26; icon: a.modelData[2]; label: a.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
                Btn { text: "Открыть"; onClicked: Sys.run(["gtk-launch", a.modelData[0]]) }
                Btn { text: "Удалить"; danger: true; onClicked: Sys.terminal("sudo ssabitov-app remove-desktop " + a.modelData[0]) }
            }
        }
    }
}
