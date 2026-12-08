import QtQuick

Page {
    title: "Уведомления"
    subtitle: "Всплывающие сообщения программ и центр уведомлений"
    Group {
        SRow {
            first: true; icon: "moon"; iconBg: "#5e5ce6"; title: "Не беспокоить"; sub: "Уведомления не всплывают, но сохраняются в центре уведомлений"
            Toggle { on: Sys.get("dnd", false); onToggled: Sys.set("dnd", !Sys.get("dnd", false)) }
        }
        SRow {
            title: "Не беспокоить в играх и полноэкранных окнах"; sub: "Ничего не всплывёт поверх игры или фильма"
            Toggle { on: Sys.get("gameDnd", true); onToggled: Sys.set("gameDnd", !Sys.get("gameDnd", true)) }
        }
    }
    Group {
        title: "Центр уведомлений"
        footer: "Откройте кликом по дате в верхней панели или клавишами Super+N."
        SRow { first: true; title: "Очистить историю уведомлений"; Btn { text: "Очистить"; onClicked: { Sys.run(["ssabitov-shell", "clearNotifications"]); Sys.toast("История уведомлений очищена") } } }
        SRow { title: "Проверить уведомления"; Btn { text: "Тест"; onClicked: Sys.run(["notify-send", "-a", "Ssabitov", "Проверка уведомлений", "Всё работает 👍"]) } }
    }
}
