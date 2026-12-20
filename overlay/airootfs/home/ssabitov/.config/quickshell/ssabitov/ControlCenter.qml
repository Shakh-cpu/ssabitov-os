// Пункт управления: плитки, громкость, яркость, обновления + страницы Wi-Fi / Bluetooth / Звук
import QtQuick

Overlay {
    id: cc
    t: Os.panel === "cc" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    ns: "ssabitov-cc"

    // применяем громкость/яркость не чаще раза в 60 мс — без лишних процессов
    Timer { id: volT; interval: 60; property real v; onTriggered: Os.setVolume(v) }
    Timer { id: briT; interval: 60; property real v; onTriggered: Os.setBrightness(v) }

    Glass {
        id: box
        anchors.right: parent.right; anchors.rightMargin: 10
        y: 38 - 10 * (1 - cc.t)
        width: 360
        height: (Os.ccPage === "main" ? mainCol.height : 480) + 28
        Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        radius: 22
        opacity: cc.t
        scale: 0.94 + 0.06 * Theme.backOut(cc.t)
        transformOrigin: Item.TopRight
        clip: true
        MouseArea { anchors.fill: parent }

        // ================= главная =================
        Column {
            id: mainCol
            x: 14 - (Os.ccPage === "main" ? 0 : 70)
            Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            opacity: Os.ccPage === "main" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
            visible: opacity > 0.01
            y: 14; width: parent.width - 28; spacing: 10

            Grid {
                columns: 2; spacing: 10; width: parent.width
                Tile {
                    width: (mainCol.width - 10) / 2; chevron: true
                    icon: Os.wifiOn ? "wifi" : "wifi-off"; title: "Wi-Fi"
                    sub: Os.ethConnected ? "Кабель подключён" : (!Os.wifiDevice ? "Нет адаптера" : (Os.wifiConnected !== "" ? Os.wifiConnected : (Os.wifiOn ? "Не подключено" : "Выкл.")))
                    active: Os.wifiOn && (Os.wifiConnected !== "" || Os.ethConnected)
                    onClicked: { Os.ccPage = "wifi"; Os.refreshWifi() }
                }
                Tile {
                    width: (mainCol.width - 10) / 2; chevron: Os.btAdapter
                    icon: "bluetooth"; title: "Bluetooth"
                    sub: !Os.btChecked ? "Проверка…" : (!Os.btAdapter ? "Нет адаптера" : (Os.btOn ? (Os.btDevices.filter(d => d.connected).length > 0 ? Os.btDevices.filter(d => d.connected)[0].name : "Вкл.") : "Выкл."))
                    active: Os.btAdapter && Os.btOn
                    disabled: Os.btChecked && !Os.btAdapter
                    onClicked: { Os.ccPage = "bt"; Os.refreshBt(true) }
                }
                Tile {
                    width: (mainCol.width - 10) / 2
                    icon: "moon"; title: "Не беспокоить"; sub: Os.dnd ? "Вкл." : "Выкл."; active: Os.dnd
                    onClicked: Os.setDnd(!Os.dnd)
                }
                Tile {
                    width: (mainCol.width - 10) / 2; chevron: true
                    icon: "volume"; title: "Звук"; sub: Os.muted ? "Без звука" : "Устройства"; active: !Os.muted
                    onClicked: { Os.ccPage = "sound"; Os.refreshSinks() }
                }
            }

            // игровой режим — одна кнопка: процессор на максимум, без анимаций и уведомлений, MangoHud + GameMode
            Rectangle {
                id: gmTile
                width: parent.width; height: 62; radius: 16
                readonly property bool on: Os.gameMode
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: gmTile.on ? "#ff375f" : (gmMa.containsMouse ? Theme.cardHi : Theme.card) }
                    GradientStop { position: 1; color: gmTile.on ? "#bf5af2" : (gmMa.containsMouse ? Theme.cardHi : Theme.card) }
                }
                scale: gmMa.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                Rectangle {
                    id: gmDot
                    x: 11; anchors.verticalCenter: parent.verticalCenter
                    width: 38; height: 38; radius: 19
                    color: gmTile.on ? "#33ffffff" : (Theme.light ? "#22000000" : "#40ffffff")
                    Image { anchors.centerIn: parent; source: gmTile.on ? Theme.iconW("gamepad") : Theme.icon("gamepad"); sourceSize: Qt.size(40, 40); width: 20; height: 20 }
                }
                Column {
                    anchors.left: gmDot.right; anchors.leftMargin: 10; anchors.right: gmSw.left; anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Игровой режим"; color: gmTile.on ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: gmTile.on ? "Максимум FPS · без анимаций · MangoHud" : "Процессор на максимум, фон на паузу"
                        color: gmTile.on ? "#e6ffffff" : Theme.dim; font.family: Theme.font; font.pixelSize: 11
                    }
                }
                Toggle { id: gmSw; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; on: gmTile.on; onToggled: Os.setGameMode(!Os.gameMode) }
                MouseArea { id: gmMa; anchors.fill: parent; anchors.rightMargin: 64; hoverEnabled: true; onClicked: Os.setGameMode(!Os.gameMode) }
            }

            Text { text: "Звук"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
            SSlider {
                tick: true; width: parent.width; icon: "speaker-dark"
                value: Os.muted ? 0 : Os.volume
                onMoved: v => { volT.v = v; if (!volT.running) volT.start() }
                onReleased: v => Os.setVolume(v)
            }
            Text { visible: Os.hasBacklight; text: "Яркость экрана"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
            SSlider {
                visible: Os.hasBacklight
                width: parent.width; icon: "sun"; value: Os.brightness
                onMoved: v => { briT.v = v; if (!briT.running) briT.start() }
                onReleased: v => Os.setBrightness(v)
            }

            // обновления
            Rectangle {
                width: parent.width; height: 54; radius: 14; color: Theme.card
                Column {
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Обновления системы"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text {
                        color: Theme.dim; font.family: Theme.font; font.pixelSize: 11
                        text: Os.isLive ? "Доступно после установки на диск"
                            : Os.updatesChecking ? "Проверяю…"
                            : Os.updatesCount < 0 ? "Нажмите «Проверить»"
                            : Os.updatesCount === 0 ? "Система обновлена ✓" : "Доступно обновлений: " + Os.updatesCount
                    }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    width: ul.width + 24; height: 30; radius: 9
                    visible: !Os.isLive
                    color: Os.updatesCount > 0 ? Theme.blue : (um.containsMouse ? "#38ffffff" : "#26ffffff")
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Text { id: ul; anchors.centerIn: parent; color: Os.updatesCount > 0 ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12; text: Os.updatesCount > 0 ? "Обновить" : "Проверить" }
                    MouseArea {
                        id: um; anchors.fill: parent; hoverEnabled: true
                        onClicked: { if (Os.updatesCount > 0) { Os.close(); Os.run(["foot", "ssabitov-update"]) } else Os.checkUpdates() }
                    }
                }
            }

            Row {
                spacing: 10
                Repeater {
                    model: [{ t: "Настройки", a: "settings" }, { t: "Обои", a: "wall" }, { t: "Питание", a: "power" }]
                    Rectangle {
                        required property var modelData
                        width: (mainCol.width - 20) / 3; height: 40; radius: 12
                        color: bm.containsMouse ? Theme.cardHi : Theme.card
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Text { anchors.centerIn: parent; text: modelData.t; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: { if (modelData.a === "settings") { Os.close(); Os.run(["ssabitov-settings"]) } else Os.show(modelData.a) } }
                    }
                }
            }
        }

        // ================= вложенные страницы =================
        Item {
            id: sub
            x: 14 + (Os.ccPage === "main" ? 70 : 0)
            Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            opacity: Os.ccPage === "main" ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 220 } }
            visible: opacity > 0.01
            y: 14; width: parent.width - 28; height: 480

            Row {
                id: head
                spacing: 10
                Rectangle {
                    width: 30; height: 30; radius: 15
                    color: back.containsMouse ? "#38ffffff" : Theme.card
                    Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -2; text: "‹"; color: Theme.fg; font.pixelSize: 22 }
                    MouseArea { id: back; anchors.fill: parent; hoverEnabled: true; onClicked: Os.ccPage = "main" }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Os.ccPage === "wifi" ? "Wi-Fi" : Os.ccPage === "bt" ? "Bluetooth" : "Звук"
                    color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.Bold
                }
            }
            Toggle {
                anchors.right: parent.right; y: 2
                visible: Os.ccPage === "wifi" ? Os.wifiDevice : Os.ccPage === "bt"
                disabled: Os.ccPage === "bt" && !Os.btAdapter
                on: Os.ccPage === "wifi" ? Os.wifiOn : Os.btOn
                onToggled: { if (Os.ccPage === "wifi") Os.setWifi(!Os.wifiOn); else Os.setBt(!Os.btOn) }
            }

            // ----- Wi-Fi -----
            Column {
                visible: Os.ccPage === "wifi"
                anchors.top: head.bottom; anchors.topMargin: 14
                width: parent.width; spacing: 6
                Text { visible: Os.ethConnected; text: "✓ Интернет по кабелю подключён"; color: Theme.green; font.family: Theme.font; font.pixelSize: 12 }
                Text {
                    visible: !Os.wifiDevice; width: parent.width; wrapMode: Text.WordWrap
                    text: "Wi-Fi адаптер не найден. На этом компьютере интернет идёт по кабелю — это нормально (в виртуальной машине Wi-Fi не бывает)."
                    color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
                }
                Text {
                    visible: Os.wifiDevice && !Os.wifiOn; width: parent.width; wrapMode: Text.WordWrap
                    text: "Wi-Fi выключен"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
                }
                Flickable {
                    width: parent.width; height: 340; clip: true
                    contentHeight: wcol.height
                    visible: Os.wifiDevice && Os.wifiOn
                    Column {
                        id: wcol
                        width: parent.width; spacing: 3
                        Repeater {
                            model: Os.ccPage === "wifi" ? Os.wifiList : []
                            Rectangle {
                                id: net
                                required property var modelData
                                readonly property bool asking: Os.wifiAsk === modelData.ssid
                                width: wcol.width; height: asking ? 94 : 42; radius: 10
                                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: nm.containsMouse || asking ? Theme.card : "transparent"
                                clip: true
                                Row {
                                    x: 12; y: 14; spacing: 2
                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            required property int index
                                            width: 3; height: 4 + index * 3; radius: 1; anchors.bottom: parent.bottom
                                            color: net.modelData.signal > index * 25 ? Theme.fg : Theme.stroke
                                        }
                                    }
                                }
                                Text {
                                    x: 40; y: 12; width: parent.width - 90; elide: Text.ElideRight
                                    text: net.modelData.ssid; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13
                                    font.weight: net.modelData.active ? Font.DemiBold : Font.Normal
                                }
                                Text {
                                    anchors.right: parent.right; anchors.rightMargin: 12; y: 12
                                    text: net.modelData.active ? "✓" : (net.modelData.secure ? "🔒" : "")
                                    color: net.modelData.active ? Theme.green : Theme.dim; font.pixelSize: 12
                                }
                                MouseArea {
                                    id: nm; width: parent.width; height: 42; hoverEnabled: true
                                    onClicked: {
                                        if (net.modelData.active || Os.wifiBusy) return
                                        if (net.modelData.secure) Os.wifiAsk = net.asking ? "" : net.modelData.ssid
                                        else Os.connectWifi(net.modelData.ssid, false, "")
                                    }
                                }
                                Row {
                                    visible: net.asking
                                    x: 12; y: 50; spacing: 8
                                    Rectangle {
                                        width: net.width - 120; height: 34; radius: 9
                                        color: Theme.card; border.color: wpw.activeFocus ? Theme.accent : Theme.stroke
                                        TextInput {
                                            id: wpw
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            echoMode: TextInput.Password; color: Theme.fg
                                            font.family: Theme.font; font.pixelSize: 13; clip: true
                                            onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                                            Keys.onReturnPressed: if (text.length >= 8) Os.connectWifi(net.modelData.ssid, true, text)
                                        }
                                        Text { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; visible: wpw.text === ""; text: "Пароль сети"; color: "#88ffffff"; font.family: Theme.font; font.pixelSize: 13 }
                                    }
                                    Rectangle {
                                        width: 84; height: 34; radius: 9; color: Theme.blue
                                        opacity: Os.wifiBusy || wpw.text.length < 8 ? 0.5 : 1
                                        Text { anchors.centerIn: parent; color: "white"; font.family: Theme.font; font.pixelSize: 12; text: Os.wifiBusy ? "…" : "Войти" }
                                        MouseArea { anchors.fill: parent; enabled: !Os.wifiBusy && wpw.text.length >= 8; onClicked: Os.connectWifi(net.modelData.ssid, true, wpw.text) }
                                    }
                                }
                            }
                        }
                        Text {
                            visible: Os.wifiList.length === 0
                            text: "Сети не найдены"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
                        }
                    }
                }
                Rectangle {
                    visible: Os.wifiDevice && Os.wifiOn
                    width: parent.width; height: 34; radius: 10
                    color: rs.containsMouse ? "#38ffffff" : Theme.card
                    Text { anchors.centerIn: parent; text: "Обновить список сетей"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                    MouseArea { id: rs; anchors.fill: parent; hoverEnabled: true; onClicked: Os.refreshWifi() }
                }
            }

            // ----- Звук -----
            Column {
                visible: Os.ccPage === "sound"
                anchors.top: head.bottom; anchors.topMargin: 14
                width: parent.width; spacing: 8
                Row {
                    spacing: 10; width: parent.width
                    SSlider {
                        tick: true; width: parent.width - 52; icon: "speaker-dark"; value: Os.muted ? 0 : Os.volume
                        onMoved: v => { volT.v = v; if (!volT.running) volT.start() }
                        onReleased: v => Os.setVolume(v)
                    }
                    Rectangle {
                        width: 42; height: 30; radius: 15
                        color: Os.muted ? Theme.red : Theme.card
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Image { anchors.centerIn: parent; source: Theme.icon(Os.muted ? "volume-off" : "volume"); sourceSize: Qt.size(36, 36); width: 17; height: 17 }
                        MouseArea { anchors.fill: parent; onClicked: Os.toggleMute() }
                    }
                }
                Text { text: "Вывод звука"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                Text { visible: Os.sinks.length === 0; text: "Звуковые устройства не найдены"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                Repeater {
                    model: Os.ccPage === "sound" ? Os.sinks : []
                    SinkRow { width: parent.width }
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Bluetooth-наушники появятся здесь сразу после подключения."
                    color: Theme.faint; font.family: Theme.font; font.pixelSize: 11
                }
            }

            // ----- Bluetooth -----
            Column {
                visible: Os.ccPage === "bt"
                anchors.top: head.bottom; anchors.topMargin: 14
                width: parent.width; spacing: 6
                Text {
                    visible: !Os.btAdapter || !Os.btOn || Os.btDevices.length === 0
                    width: parent.width; wrapMode: Text.WordWrap
                    color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
                    text: !Os.btChecked ? "Проверяю Bluetooth…"
                        : !Os.btAdapter ? "На этом компьютере нет Bluetooth-адаптера (или он выключен в BIOS). Можно подключить USB-адаптер — он заработает сразу."
                        : !Os.btOn ? "Bluetooth выключен. Включите переключатель справа."
                        : Os.btScanning ? "Ищу устройства… Включите на наушниках режим сопряжения."
                        : "Устройств нет. Включите на наушниках режим сопряжения и нажмите «Найти устройства»."
                }
                Flickable {
                    visible: Os.btAdapter && Os.btOn
                    width: parent.width; height: 330; clip: true
                    contentHeight: bcol.height
                    Column {
                        id: bcol
                        width: parent.width; spacing: 3
                        Repeater {
                            model: Os.ccPage === "bt" ? Os.btDevices : []
                            Rectangle {
                                id: dev
                                required property var modelData
                                width: bcol.width; height: 48; radius: 10
                                color: dm.containsMouse ? Theme.card : "transparent"
                                Rectangle {
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: 32; height: 32; radius: 16
                                    color: dev.modelData.connected ? Theme.blue : "#33ffffff"
                                    Image { anchors.centerIn: parent; source: dev.modelData.connected ? Theme.iconW("bluetooth") : Theme.icon("bluetooth"); sourceSize: Qt.size(32, 32); width: 15; height: 15 }
                                    RotationAnimation on rotation { running: Os.btBusy === dev.modelData.mac; from: 0; to: 360; duration: 1200; loops: Animation.Infinite }
                                }
                                Column {
                                    x: 52; anchors.verticalCenter: parent.verticalCenter
                                    Text { text: dev.modelData.name; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; width: bcol.width - 70; elide: Text.ElideRight }
                                    Text {
                                        color: dev.modelData.connected ? Theme.green : Theme.dim; font.family: Theme.font; font.pixelSize: 11
                                        text: Os.btBusy === dev.modelData.mac ? "Подключение…" : (dev.modelData.connected ? "Подключено" : "Нажмите, чтобы подключить")
                                    }
                                }
                                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; enabled: Os.btBusy === ""; onClicked: Os.btToggleDevice(dev.modelData) }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: Os.btAdapter && Os.btOn
                    width: parent.width; height: 34; radius: 10
                    color: Os.btScanning ? Theme.blue : (sc.containsMouse ? "#38ffffff" : Theme.card)
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Text { anchors.centerIn: parent; text: Os.btScanning ? "Поиск устройств…" : "Найти устройства"; color: Os.btScanning ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                    MouseArea { id: sc; anchors.fill: parent; hoverEnabled: true; enabled: !Os.btScanning; onClicked: Os.refreshBt(true) }
                }
            }
        }
    }
}
