// Верхняя панель
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: bar
    property real boot: 0
    WlrLayershell.namespace: "ssabitov-bar"
    WlrLayershell.layer: Os.panel === "launcher" ? WlrLayer.Overlay : WlrLayer.Top
    anchors { top: true; left: true; right: true }
    implicitHeight: 30
    color: "transparent"

    Rectangle { anchors.fill: parent; color: Theme.barBg; opacity: bar.boot; Behavior on color { ColorAnimation { duration: 300 } } }

    Item {
        anchors.fill: parent
        opacity: bar.boot
        transform: Translate { y: -14 * (1 - bar.boot) }

        // ---------- слева ----------
        Row {
            anchors.left: parent.left; anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            BarButton {
                highlighted: Os.panel === "menu"
                onClicked: Os.toggle("menu")
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    source: Theme.assets + (Theme.light ? "logo-mark-dark.svg" : "logo-mark.svg")
                    sourceSize: Qt.size(56, 42); width: 24; height: 18
                    rotation: Os.panel === "menu" ? -8 : 0
                    Behavior on rotation { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                }
            }
            Row {
                visible: Theme.showStats
                anchors.verticalCenter: parent.verticalCenter
                spacing: 11
                Repeater {
                    model: ["CPU  " + Os.cpu + "%", "RAM  " + Os.ram + "%", "SSD  " + Os.ssd + "%", Os.speed(Os.tx) + " / " + Os.speed(Os.rx)]
                    Row {
                        required property var modelData
                        required property int index
                        spacing: 11
                        Rectangle { visible: index > 0; width: 1; height: 13; color: Theme.stroke; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData; color: Theme.barFg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
                Canvas {
                    width: 34; height: 15
                    anchors.verticalCenter: parent.verticalCenter
                    property var pts: Os.cpuHistory
                    onPtsChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        c.strokeStyle = Theme.light ? "rgba(0,0,0,0.7)" : "rgba(255,255,255,0.85)"; c.lineWidth = 1.3; c.lineJoin = "round"
                        c.beginPath()
                        for (let i = 0; i < pts.length; i++) {
                            const x = i * width / (pts.length - 1), y = height - 1 - (pts[i] / 100) * (height - 2)
                            if (i === 0) c.moveTo(x, y); else c.lineTo(x, y)
                        }
                        c.stroke()
                    }
                }
            }
        }

        // ---------- по центру: дата и время ----------
        BarButton {
            anchors.centerIn: parent
            highlighted: Os.panel === "notif"
            onClicked: Os.toggle("notif")
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                Text { visible: Theme.showDate; text: clock.date.toLocaleString(Qt.locale("ru_RU"), "ddd d MMMM"); color: Theme.barFg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
                Text { text: Qt.formatDateTime(clock.date, (Theme.clock24 ? "HH:mm" : "h:mm") + (Theme.clockSeconds ? ":ss" : "") + (Theme.clock24 ? "" : " AP")); color: Theme.barFg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                // точка — есть уведомления в центре
                Rectangle {
                    width: 6; height: 6; radius: 3; color: Theme.blue
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Os.history.length > 0 && Os.panel !== "notif"
                }
            }
        }
        SystemClock { id: clock; precision: Theme.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes }

        // ---------- справа ----------
        Row {
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            // раскладка
            BarButton {
                onClicked: Os.run(["swaymsg", "input", "type:keyboard", "xkb_switch_layout", "next"])
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 18; radius: 5
                    color: "transparent"; border.color: Theme.barFg; border.width: 1.2
                    Text {
                        id: lay
                        anchors.centerIn: parent
                        text: Os.layout; color: Theme.barFg
                        font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold
                    }
                    SequentialAnimation on scale {
                        id: layPop; running: false
                        NumberAnimation { to: 1.18; duration: 110; easing.type: Easing.OutQuad }
                        NumberAnimation { to: 1; duration: 260; easing.type: Easing.OutBack }
                    }
                    Connections { target: Os; function onLayoutChanged() { layPop.restart() } }
                }
            }
            // батарея (только если она есть)
            BarButton {
                visible: Os.battery >= 0
                onClicked: Os.notify("Батарея", Os.battery + "% — " + (Os.charging ? "заряжается" : "от батареи"), "")
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Text { visible: Theme.batteryPercent; text: Os.battery + "%"; color: Theme.barFg; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                    Item {
                        width: 25; height: 12; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { width: 22; height: 12; radius: 3.5; color: "transparent"; border.color: Theme.barFg; border.width: 1.2; opacity: 0.8 }
                        Rectangle { x: 23; y: 4; width: 2; height: 4; radius: 1; color: Theme.barFg; opacity: 0.8 }
                        Rectangle {
                            x: 2; y: 2; height: 8; radius: 2
                            width: Math.max(2, 18 * Os.battery / 100)
                            color: Os.charging ? Theme.green : (Os.battery <= 15 ? Theme.red : Theme.barFg)
                            Behavior on width { NumberAnimation { duration: 400 } }
                        }
                        Text { visible: Os.charging; anchors.centerIn: parent; anchors.horizontalCenterOffset: -1; text: "⚡"; color: "white"; font.pixelSize: 9; style: Text.Outline; styleColor: "#80000000" }
                    }
                }
            }
            BarButton { icon: Os.wifiOn && (Os.wifiConnected !== "" || Os.ethConnected || !Os.wifiDevice) ? "wifi" : "wifi-off"; onClicked: { Os.show("cc"); Os.ccPage = "wifi"; Os.refreshWifi() } }
            BarButton { visible: Os.btAdapter; icon: "bluetooth"; iconOpacity: Os.btOn ? 1 : 0.4; onClicked: { Os.show("cc"); Os.ccPage = "bt"; Os.refreshBt(true) } }
            BarButton {
                icon: "moon"; iconOpacity: Os.dnd ? 1 : 0.85; highlighted: Os.dnd
                onClicked: { Os.setDnd(!Os.dnd) }
            }
            BarButton {
                icon: Os.muted || Os.volume === 0 ? "volume-off" : "volume"
                highlighted: Os.panel === "volume"
                onClicked: Os.toggle("volume")
            }
            BarButton { icon: "cc"; highlighted: Os.panel === "cc"; onClicked: Os.toggle("cc") }
            BarButton { icon: "power"; highlighted: Os.panel === "power"; onClicked: Os.toggle("power") }
        }
    }
}
