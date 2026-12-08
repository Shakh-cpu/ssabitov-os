// Центр уведомлений: дата, календарь, история уведомлений
import QtQuick

Overlay {
    id: nc
    t: Os.panel === "notif" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    ns: "ssabitov-notifications"
    SystemClockProxy { id: clk }

    Glass {
        id: panel
        anchors.right: parent.right; anchors.rightMargin: 10 - (1 - nc.t) * 400
        y: 38; width: 370
        height: parent.height - 38 - 100
        radius: 22
        opacity: Math.min(1, nc.t * 1.4)
        MouseArea { anchors.fill: parent }

        Column {
            id: hdr
            x: 18; y: 16; width: parent.width - 36; spacing: 10
            // дата
            Row {
                spacing: 12
                Text { text: Qt.formatDateTime(clk.date, "d"); color: Theme.fg; font.family: Theme.font; font.pixelSize: 46; font.weight: Font.Light }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: clk.date.toLocaleString(Qt.locale("ru_RU"), "dddd"); color: Theme.red; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; font.capitalization: Font.Capitalize }
                    Text { text: clk.date.toLocaleString(Qt.locale("ru_RU"), "MMMM yyyy"); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13; font.capitalization: Font.Capitalize }
                }
            }
            // календарь месяца
            Grid {
                id: cal
                columns: 7; spacing: 4
                readonly property var d: clk.date
                readonly property int first: (new Date(d.getFullYear(), d.getMonth(), 1).getDay() + 6) % 7
                readonly property int days: new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
                Repeater {
                    model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
                    Text { required property var modelData; width: 44; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                }
                Repeater {
                    model: 42
                    Rectangle {
                        required property int index
                        readonly property int day: index - cal.first + 1
                        readonly property bool valid: day >= 1 && day <= cal.days
                        readonly property bool today: valid && day === cal.d.getDate()
                        width: 44; height: 28; radius: 14
                        visible: index < Math.ceil((cal.first + cal.days) / 7) * 7
                        color: today ? Theme.red : "transparent"
                        Text { anchors.centerIn: parent; text: parent.valid ? parent.day : ""; color: parent.today ? "white" : (index % 7 >= 5 ? Theme.dim : Theme.fg); font.family: Theme.font; font.pixelSize: 12; font.weight: parent.today ? Font.Bold : Font.Normal }
                    }
                }
            }
            Rectangle { width: parent.width; height: 1; color: Theme.stroke }
            Row {
                width: parent.width
                Text { text: "Уведомления"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold; width: parent.width - clr.width - dndRow.width - 10; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    id: dndRow; spacing: 6; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Не беспокоить"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                    Toggle { on: Os.dnd; onToggled: Os.setDnd(!Os.dnd); scale: 0.8 }
                }
                Item { width: 10; height: 1 }
                Text {
                    id: clr
                    visible: Os.history.length > 0
                    text: "Очистить"; color: Theme.blue; font.family: Theme.font; font.pixelSize: 12
                    anchors.verticalCenter: parent.verticalCenter
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Os.clearHistory() }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: hdr.bottom; anchors.topMargin: 40
            visible: Os.history.length === 0
            text: "Нет уведомлений"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 14
        }

        ListView {
            id: list
            anchors.top: hdr.bottom; anchors.topMargin: 12
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.bottomMargin: 12
            clip: true; spacing: 8
            model: nc.t > 0 ? Os.history : []
            add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: 260; easing.type: Easing.OutBack } }
            remove: Transition { NumberAnimation { properties: "opacity"; to: 0; duration: 180 } }
            displaced: Transition { NumberAnimation { properties: "y"; duration: 240; easing.type: Easing.OutCubic } }
            delegate: Rectangle {
                id: n
                required property var modelData
                required property int index
                width: list.width; height: Math.max(62, txt.height + 22); radius: 14
                color: nm.containsMouse ? Theme.cardHi : Theme.card
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                property real t: 0
                Component.onCompleted: t = 1
                Behavior on t { NumberAnimation { duration: 300 + n.index * 40; easing.type: Easing.OutCubic } }
                opacity: t
                transform: Translate { x: (1 - n.t) * 40 }
                AppIcon { x: 12; y: 12; size: 34; icon: n.modelData.icon && n.modelData.icon.indexOf("/") === -1 ? n.modelData.icon : ""; logo: !n.modelData.icon; label: n.modelData.app }
                Column {
                    id: txt
                    x: 56; y: 11; width: parent.width - 90; spacing: 2
                    Row {
                        width: parent.width
                        Text { text: n.modelData.app; color: Theme.faint; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold; width: parent.width - 50 }
                        Text { text: Qt.formatDateTime(n.modelData.time, "HH:mm"); color: Theme.faint; font.family: Theme.font; font.pixelSize: 10; width: 50; horizontalAlignment: Text.AlignRight }
                    }
                    Text { text: n.modelData.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                    Text { visible: text !== ""; text: n.modelData.body; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
                }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true }
                Rectangle {
                    visible: nm.containsMouse
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                    width: 20; height: 20; radius: 10; color: "#40ffffff"
                    Text { anchors.centerIn: parent; text: "×"; color: Theme.fg; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; onClicked: Os.removeHistory(n.modelData.id) }
                }
            }
        }
    }
}
