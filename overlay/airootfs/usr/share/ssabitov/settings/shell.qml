// =====================================================================
//  Ssabitov — приложение «Настройки»
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    IpcHandler {
        target: "settings"
        function page(id: string): void { Sys.page = id }
    }
    FloatingWindow {
        id: win
        title: "Настройки"
        implicitWidth: 1040
        implicitHeight: 700
        color: Theme.light ? "#ececf0" : "#17181e"
        onVisibleChanged: if (!visible) Qt.quit()

        readonly property var pages: [
            { group: "Подключения" },
            { id: "wifi", t: "Wi-Fi и сеть", i: "wifi", c: "#0a84ff", k: "интернет вайфай сеть ip кабель ethernet" },
            { id: "bt", t: "Bluetooth", i: "bluetooth", c: "#0a84ff", k: "блютуз наушники колонка мышь" },
            { group: "Система" },
            { id: "sound", t: "Звук", i: "volume", c: "#ff375f", k: "громкость микрофон динамики наушники" },
            { id: "display", t: "Экран", i: "monitor", c: "#5e5ce6", k: "разрешение масштаб ночной режим яркость монитор частота" },
            { id: "appearance", t: "Внешний вид", i: "palette", c: "#bf5af2", k: "тема светлая тёмная цвет акцент обои анимации" },
            { id: "desktop", t: "Рабочий стол и Dock", i: "dock", c: "#64d2ff", k: "док панель часы значки размер" },
            { id: "notif", t: "Уведомления", i: "bell", c: "#ff453a", k: "не беспокоить уведомления" },
            { id: "energy", t: "Аккумулятор и питание", i: "battery", c: "#30d158", k: "батарея питание сон блокировка экран выключение" },
            { group: "Пользователь" },
            { id: "user", t: "Пользователь и пароль", i: "user", c: "#8e8e93", k: "пароль имя аккаунт" },
            { id: "lang", t: "Язык и регион", i: "globe", c: "#0a84ff", k: "язык русский английский раскладка регион" },
            { id: "time", t: "Дата и время", i: "clock", c: "#ff9f0a", k: "время дата часовой пояс алматы" },
            { id: "security", t: "Безопасность", i: "shield", c: "#30d158", k: "файрвол защита шифрование блокировка" },
            { group: "Ввод" },
            { id: "keyboard", t: "Клавиатура", i: "keyboard", c: "#8e8e93", k: "клавиатура раскладка повтор язык переключение" },
            { id: "mouse", t: "Мышь и тачпад", i: "mouse", c: "#8e8e93", k: "мышь тачпад скорость прокрутка курсор" },
            { id: "shortcuts", t: "Горячие клавиши", i: "command", c: "#8e8e93", k: "сочетания клавиши горячие" },
            { group: "Программы" },
            { id: "defaults", t: "Приложения по умолчанию", i: "star", c: "#ff9f0a", k: "браузер по умолчанию открывать" },
            { id: "apps", t: "Программы", i: "grid", c: "#5e5ce6", k: "удалить установить приложения программы" },
            { id: "games", t: "Игры", i: "gamepad", c: "#ff375f", k: "игры steam fps производительность игровой режим" },
            { group: "Обслуживание" },
            { id: "storage", t: "Память и диск", i: "disk", c: "#8e8e93", k: "память диск место очистка кэш корзина озу" },
            { id: "updates", t: "Обновления", i: "refresh", c: "#0a84ff", k: "обновления обновить" },
            { id: "about", t: "О системе", i: "info", c: "#8e8e93", k: "о системе версия процессор имя компьютера" }
        ]
        property string query: ""
        readonly property var shown: pages.filter(p => p.group ? query === "" : (query === "" || (p.t + " " + p.k).toLowerCase().indexOf(query.toLowerCase()) !== -1))
        function pageFile(id) {
            const m = { wifi: "PageNetwork", bt: "PageBluetooth", sound: "PageSound", display: "PageDisplay", appearance: "PageAppearance", desktop: "PageDesktop",
                        notif: "PageNotif", energy: "PageEnergy", user: "PageUser", lang: "PageLang", time: "PageTime", security: "PageSecurity",
                        keyboard: "PageKeyboard", mouse: "PageMouse", shortcuts: "PageShortcuts", defaults: "PageDefaults", apps: "PageApps",
                        games: "PageGames", storage: "PageStorage", updates: "PageUpdates", about: "PageAbout" }
            return (m[id] || "PageAbout") + ".qml"
        }

        // ---------- боковое меню ----------
        Rectangle {
            id: side
            width: 250; height: parent.height
            color: Theme.light ? "#e2e2e7" : "#1e2028"
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.stroke }

            // логотип системы
            Row {
                id: brand
                x: 18; y: 16; spacing: 10
                Image {
                    source: Theme.assets + "logo-app.svg"; sourceSize: Qt.size(84, 84); width: 34; height: 34; smooth: true
                    anchors.verticalCenter: parent.verticalCenter
                    NumberAnimation on rotation { from: -25; to: 0; duration: 700; easing.type: Easing.OutBack }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Ssabitov"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.Bold }
                    Text { text: "Настройки"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                }
            }
            // карточка пользователя
            Item {
                id: me
                x: 12; anchors.top: brand.bottom; anchors.topMargin: 12; width: parent.width - 24; height: 58
                Rectangle { anchors.fill: parent; radius: 10; color: Theme.hover; opacity: um.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                Rectangle {
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: 20
                    gradient: Gradient { GradientStop { position: 0; color: "#ff7a59" } GradientStop { position: 1; color: "#5b4bff" } }
                    Text { anchors.centerIn: parent; text: (Sys.realName || "S").charAt(0).toUpperCase(); color: "white"; font.family: Theme.font; font.pixelSize: 18; font.weight: Font.Bold }
                }
                Column {
                    x: 58; anchors.verticalCenter: parent.verticalCenter
                    Text { text: Sys.realName || Sys.user; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { text: "Учётная запись Ssabitov"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                }
                MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; onClicked: Sys.page = "user" }
            }
            // поиск
            Rectangle {
                id: searchBox
                x: 12; anchors.top: me.bottom; anchors.topMargin: 10
                width: parent.width - 24; height: 30; radius: 8
                color: Theme.light ? "#d4d4da" : "#2a2c36"
                border.color: si.activeFocus ? Theme.accent : "transparent"; border.width: 2
                Image { x: 9; anchors.verticalCenter: parent.verticalCenter; source: Theme.assets + "icons/search-dark2.svg"; sourceSize: Qt.size(30, 30); width: 14; height: 14 }
                TextInput {
                    id: si
                    x: 30; width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; clip: true; selectionColor: Theme.accent
                    onTextChanged: { win.query = text; const f = win.shown.filter(p => !p.group); if (text !== "" && f.length > 0) Sys.page = f[0].id }
                    Keys.onEscapePressed: text = ""
                }
                Text { x: 30; anchors.verticalCenter: parent.verticalCenter; visible: si.text === ""; text: "Поиск"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
            }
            ListView {
                id: nav
                anchors.top: searchBox.bottom; anchors.topMargin: 8
                anchors.bottom: parent.bottom; anchors.bottomMargin: 8
                x: 8; width: parent.width - 16
                clip: true; boundsBehavior: Flickable.StopAtBounds
                model: win.shown
                delegate: Item {
                    id: it
                    required property var modelData
                    width: nav.width; height: modelData.group ? 30 : 34
                    Text { visible: !!it.modelData.group; x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; text: it.modelData.group || ""; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                    Rectangle {
                        visible: !it.modelData.group
                        anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1; radius: 8
                        color: Sys.page === it.modelData.id ? Theme.accent : (nm.containsMouse ? Theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                    Rectangle {
                        visible: !it.modelData.group
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 6; color: it.modelData.c || "transparent"
                        border.color: Sys.page === it.modelData.id ? "#66ffffff" : "transparent"
                        Image { anchors.centerIn: parent; source: it.modelData.i ? Theme.iconW(it.modelData.i) : ""; sourceSize: Qt.size(30, 30); width: 14; height: 14 }
                    }
                    Text {
                        visible: !it.modelData.group
                        x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight
                        text: it.modelData.t || ""
                        color: Sys.page === it.modelData.id ? "white" : Theme.fg
                        font.family: Theme.font; font.pixelSize: 13
                    }
                    MouseArea { id: nm; anchors.fill: parent; enabled: !it.modelData.group; hoverEnabled: true; onClicked: Sys.page = it.modelData.id }
                }
            }
        }

        // ---------- содержимое ----------
        Item {
            id: content
            anchors.left: side.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
            Loader {
                id: loader
                anchors.fill: parent
                source: win.pageFile(Sys.page)
                asynchronous: false
                onLoaded: { item.opacity = 0; appear.restart() }
            }
            ParallelAnimation {
                id: appear
                NumberAnimation { target: loader.item; property: "opacity"; from: 0; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
                NumberAnimation { target: loader.item; property: "contentY"; from: -14; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
            }
        }

        // ---------- всплывающий список для Pick ----------
        Item {
            id: picker
            anchors.fill: parent
            visible: false
            z: 100
            property var items: []
            property int cur: -1
            property var cb: null
            function open(anchor, model, current, callback) {
                const p = anchor.mapToItem(win.contentItem, 0, anchor.height + 4)
                items = model; cur = current; cb = callback
                list.width = Math.max(anchor.width, 200)
                list.x = Math.min(p.x, win.width - list.width - 10)
                const h = Math.min(320, model.length * 30 + 10)
                list.height = h
                list.y = p.y + h > win.height - 10 ? p.y - anchor.height - 8 - h : p.y
                visible = true
                lv.positionViewAtIndex(Math.max(0, current), ListView.Center)
            }
            Component.onCompleted: Sys.picker = picker
            MouseArea { anchors.fill: parent; onClicked: picker.visible = false; onWheel: {} }
            Rectangle {
                id: list
                radius: 10; color: Theme.light ? "#fbfbfd" : "#2a2c36"; border.color: Theme.stroke
                ListView {
                    id: lv
                    anchors.fill: parent; anchors.margins: 5; clip: true
                    model: picker.items
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: lv.width; height: 30; radius: 6
                        color: dm.containsMouse ? Theme.accent : "transparent"
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34; elide: Text.ElideRight; text: modelData; color: dm.containsMouse ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                        Text { visible: index === picker.cur; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "✓"; color: dm.containsMouse ? "white" : Theme.accent; font.pixelSize: 12 }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { picker.visible = false; if (picker.cb) picker.cb(index) } }
                    }
                }
            }
        }
    }
}
