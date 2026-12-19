import QtQuick

Page {
    id: pg
    title: "Рабочий стол и Dock"
    subtitle: "Размер дока, верхняя панель и значки рабочего стола"
    Group {
        title: "Dock"
        SRow {
            first: true; icon: "dock"; iconBg: "#64d2ff"; title: "Размер по экрану"; sub: "Как на макете: значки подстраиваются под высоту экрана"
            Toggle { on: Sys.get("dockSize", 0) === 0; onToggled: Sys.set("dockSize", Sys.get("dockSize", 0) === 0 ? 44 : 0) }
        }
        SRow {
            title: "Размер значков"; sub: Sys.get("dockSize", 0) > 0 ? Sys.get("dockSize", 0) + " пикс." : "выключите «по экрану», чтобы задать вручную"
            opacity: Sys.get("dockSize", 0) > 0 ? 1 : 0.4
            SSlider { width: 260; enabled: Sys.get("dockSize", 0) > 0; value: (Sys.get("dockSize", 44) - 30) / 0.5; onReleased: v => Sys.set("dockSize", Math.round(30 + v * 0.5)) }
        }
        SRow {
            title: "Увеличение под курсором"; sub: "Значки плавно увеличиваются, как в macOS"
            Toggle { on: Sys.get("dockMagnify", true); onToggled: Sys.set("dockMagnify", !Sys.get("dockMagnify", true)) }
        }
    }
    Group {
        title: "Верхняя панель"
        SRow { first: true; title: "Показывать CPU, RAM, диск и сеть"; Toggle { on: Sys.get("showStats", true); onToggled: Sys.set("showStats", !Sys.get("showStats", true)) } }
        SRow { title: "Показывать дату"; Toggle { on: Sys.get("showDate", true); onToggled: Sys.set("showDate", !Sys.get("showDate", true)) } }
        SRow { title: "24-часовой формат"; Toggle { on: Sys.get("clock24", true); onToggled: Sys.set("clock24", !Sys.get("clock24", true)) } }
        SRow { title: "Показывать секунды"; Toggle { on: Sys.get("clockSeconds", false); onToggled: Sys.set("clockSeconds", !Sys.get("clockSeconds", false)) } }
        SRow { title: "Процент заряда батареи"; Toggle { on: Sys.get("batteryPercent", true); onToggled: Sys.set("batteryPercent", !Sys.get("batteryPercent", true)) } }
    }
    Group {
        title: "Рабочий стол"
        footer: "Значки можно свободно перетаскивать мышью, выделять рамкой и удалять правой кнопкой."
        SRow {
            first: true; title: "Размер значков"; sub: Sys.get("deskIcon", 58) + " пикс."
            SSlider { width: 260; value: (Sys.get("deskIcon", 58) - 40) / 0.4; onReleased: v => Sys.set("deskIcon", Math.round(40 + v * 0.4)) }
        }
        SRow { title: "Папка рабочего стола"; Btn { text: "Открыть"; onClicked: Sys.run(["ssabitov-run", "files", Sys.home + "/Desktop"]) } }
    }
}
