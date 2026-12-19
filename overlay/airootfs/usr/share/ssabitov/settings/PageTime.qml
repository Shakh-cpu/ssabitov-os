import QtQuick
import QtQuick.Controls.Basic
import Quickshell

Page {
    id: pg
    title: "Дата и время"
    subtitle: "Часовой пояс, синхронизация и формат часов"
    property string tz: ""
    property bool ntp: true
    property var zones: []
    property string filter: ""
    readonly property var shown: zones.filter(z => filter === "" || z.toLowerCase().indexOf(filter.toLowerCase()) !== -1).slice(0, 400)
    SystemClock { id: clk; precision: SystemClock.Seconds }
    function refresh() {
        Sys.q("timedatectl show -p Timezone --value; timedatectl show -p NTP --value; echo ---; timedatectl list-timezones", out => {
            pg.tz = out[0] || ""; pg.ntp = out[1] === "yes"; pg.zones = out.slice(out.indexOf("---") + 1)
        })
    }
    Component.onCompleted: refresh()

    Item {
        width: parent.width; height: 110
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Text { text: Qt.formatDateTime(clk.date, Sys.get("clock24", true) ? "HH:mm:ss" : "h:mm:ss AP"); color: Theme.fg; font.family: Theme.font; font.pixelSize: 48; font.weight: Font.Light }
            Text { text: clk.date.toLocaleString(Qt.locale("ru_RU"), "dddd, d MMMM yyyy") + " · " + pg.tz; color: Theme.dim; font.family: Theme.font; font.pixelSize: 14 }
        }
    }
    Group {
        title: "Время"
        SRow {
            first: true; icon: "clock"; iconBg: "#ff9f0a"; title: "Устанавливать время автоматически"; sub: "Через интернет — всегда точное время"
            Toggle { on: pg.ntp; onToggled: Sys.root(["ntp", pg.ntp ? "off" : "on"], (o, c) => { if (c === 0) pg.ntp = !pg.ntp }) }
        }
        SRow {
            visible: !pg.ntp
            title: "Задать вручную"; sub: "Формат: ГГГГ-ММ-ДД ЧЧ:ММ"
            Field { id: manual; width: 180; text: Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm") }
            Btn { text: "Установить"; primary: true; onClicked: Sys.root(["settime", manual.text], (o, c) => { if (c === 0) Sys.toast("Время установлено") }) }
        }
        SRow { title: "24-часовой формат"; Toggle { on: Sys.get("clock24", true); onToggled: Sys.set("clock24", !Sys.get("clock24", true)) } }
        SRow { title: "Секунды в верхней панели"; Toggle { on: Sys.get("clockSeconds", false); onToggled: Sys.set("clockSeconds", !Sys.get("clockSeconds", false)) } }
    }
    Group {
        title: "Часовой пояс"
        SRow {
            first: true; icon: "globe"; iconBg: "#0a84ff"; title: "Текущий"; sub: pg.tz
            Btn { text: "Алматы"; visible: pg.tz !== "Asia/Almaty"; onClicked: Sys.root(["timezone", "Asia/Almaty"], (o, c) => { if (c === 0) pg.refresh() }) }
        }
        SRow { title: "Поиск города"; Field { width: 260; placeholder: "Например: Almaty, Moscow, Astana"; onTextChanged: pg.filter = text } }
        Item {
            width: parent.width; height: 240
            ListView {
                ScrollBar.vertical: ThinBar {}
                id: zl
                anchors.fill: parent; anchors.margins: 6; clip: true
                model: pg.shown
                delegate: Rectangle {
                    required property var modelData
                    width: zl.width; height: 30; radius: 6
                    color: modelData === pg.tz ? Theme.accent : (zm.containsMouse ? Theme.hover : "transparent")
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.replace(/_/g, " "); color: modelData === pg.tz ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                    MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; onClicked: Sys.root(["timezone", modelData], (o, c) => { if (c === 0) { pg.tz = modelData; Sys.toast("Часовой пояс: " + modelData) } }) }
                }
            }
        }
    }
}
