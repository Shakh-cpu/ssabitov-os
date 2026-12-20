import QtQuick

Page {
    title: "Горячие клавиши"
    subtitle: "Win — клавиша с логотипом Windows (в Linux её называют Super)"
    readonly property var groups: [
        ["Система", [["Win + Пробел  или  Win + S", "Поиск: приложения, файлы, калькулятор, курсы валют"], ["Win + V", "История буфера обмена"], ["Win + A  или  Win + C", "Пункт управления"], ["Win + G", "Игровой режим вкл/выкл"], ["Win + L  или  Ctrl + Alt + Del", "Заблокировать экран"], ["Win + D", "Launchpad (все приложения)"], ["Win + N", "Центр уведомлений"], ["Win + I", "Настройки"], ["Win + W", "Обои"], ["Shift + Alt", "Сменить язык ввода"]]],
        ["Окна (как в Windows)", [["Win + ←  /  Win + →", "Окно на левую / правую половину экрана"], ["Win + ↑", "Развернуть окно"], ["Win + ↓", "Вернуть размер / свернуть"], ["Alt + Tab", "Переключение окон (держите Alt)"], ["Win + Tab", "Обзор всех окон"], ["Win + Q  или  Alt + F4", "Закрыть окно"], ["Win + M", "Свернуть окно"], ["Win + F", "Полноэкранный режим"], ["Win + перетаскивание", "Двигать окно за любое место"]]],
        ["Снимки экрана", [["Print Screen", "Весь экран → файл и буфер обмена"], ["Win + Print Screen", "Весь экран (как в Windows)"], ["Shift + Print Screen", "Выделенная область"], ["Alt + Print Screen", "Активное окно"], ["Win + Shift + S  или  Ctrl + Print", "Область с пометками: стрелки, рамки, текст, маркер"]]],
        ["Рабочие столы", [["Win + Ctrl + ←  /  →", "Соседний рабочий стол"], ["Win + Shift + ←  /  →", "Перенести окно на соседний стол"], ["Win + 1…5", "Перейти на рабочий стол"], ["Win + Shift + 1…5", "Перенести окно"]]],
        ["Жесты тачпада", [["3 пальца влево / вправо", "Соседний рабочий стол"], ["3 пальца вверх", "Обзор всех окон"], ["3 пальца вниз", "Launchpad"], ["4 пальца вверх", "Поиск"], ["Щипок 4 пальцами", "Launchpad"]]],
        ["Программы", [["Win + Enter", "Терминал"], ["Win + E", "Файлы"], ["Win + B", "Браузер Light"], ["Ctrl + Shift + Esc", "Мониторинг системы"]]]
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
