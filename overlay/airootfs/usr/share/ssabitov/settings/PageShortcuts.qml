import QtQuick

Page {
    title: "Горячие клавиши"
    subtitle: "Super — это клавиша с логотипом Windows"
    readonly property var groups: [
        ["Система", [["Super + L  или  Ctrl + Alt + Del", "Заблокировать экран"], ["Super + D", "Launchpad (все приложения)"], ["Super + C", "Пункт управления"], ["Super + N", "Центр уведомлений"], ["Super + I", "Настройки"], ["Super + W", "Обои"], ["Shift + Alt", "Сменить язык ввода"]]],
        ["Окна", [["Alt + Tab", "Переключение окон (держите Alt)"], ["Super + Tab", "Обзор всех окон"], ["Super + Q  или  Alt + F4", "Закрыть окно"], ["Super + M", "Свернуть окно"], ["Super + ↑", "Развернуть на весь экран"], ["Super + F", "Полноэкранный режим"], ["Super + перетаскивание", "Двигать окно за любое место"]]],
        ["Программы", [["Super + Enter", "Терминал"], ["Super + E", "Файлы"], ["Super + B", "Браузер"]]],
        ["Снимки экрана", [["Print Screen", "Снимок всего экрана"], ["Shift + Print  или  Super + Shift + S", "Снимок области"]]],
        ["Рабочие столы", [["Super + 1…5", "Перейти на рабочий стол"], ["Super + Shift + 1…5", "Перенести окно"]]]
    ]
    Repeater {
        model: groups
        Group {
            required property var modelData
            title: modelData[0]
            Repeater {
                model: modelData[1]
                SRow {
                    required property var modelData
                    required property int index
                    first: index === 0
                    title: modelData[1]
                    Rectangle {
                        height: 24; width: kt.width + 18; radius: 6
                        color: Theme.card; border.color: Theme.stroke
                        Text { id: kt; anchors.centerIn: parent; text: modelData[0]; color: Theme.fg; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Medium }
                    }
                }
            }
        }
    }
}
