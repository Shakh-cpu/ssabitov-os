// Меню логотипа, питание, контекстное меню, диалоги, «О системе», обои
import Quickshell
import QtQuick

Scope {
    id: menus
    signal lockRequested()

    // ===== меню логотипа =====
    Overlay {
        id: m1
        t: Os.panel === "menu" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Glass {
            x: 8; y: 34 - 6 * (1 - m1.t)
            width: 270; height: c1.height + 12; radius: 12
            opacity: m1.t; scale: 0.95 + 0.05 * m1.t; transformOrigin: Item.TopLeft
            MouseArea { anchors.fill: parent }
            Column {
                id: c1
                x: 6; y: 6; width: parent.width - 12
                MenuRow { text: "Об этой системе"; onClicked: Os.show("about") }
                MenuRow { text: "Настройки…"; hint: "Super I"; onClicked: { Os.close(); Os.run(["ssabitov-settings"]) } }
                MenuRow { visible: Os.isLive; text: "Установить Ssabitov на диск…"; onClicked: { Os.close(); Os.run(["foot", "sudo", "ssabitov-install"]) } }
                Rectangle { width: parent.width; height: 1; color: Theme.stroke }
                MenuRow { text: "Приложения"; hint: "Super D"; onClicked: Os.show("launcher") }
                MenuRow { text: "Все окна"; hint: "Super Tab"; onClicked: { Os.close(); Os.snap(() => Os.show("overview")) } }
                MenuRow { text: "Пункт управления"; hint: "Super C"; onClicked: Os.show("cc") }
                MenuRow { text: "Уведомления"; hint: "Super N"; onClicked: Os.show("notif") }
                MenuRow { text: "Обои…"; hint: "Super W"; onClicked: Os.show("wall") }
                MenuRow { text: "Терминал"; hint: "Super ↵"; onClicked: { Os.close(); Os.run(["foot"]) } }
                Rectangle { width: parent.width; height: 1; color: Theme.stroke }
                MenuRow { text: "Заблокировать экран"; hint: "Ctrl Alt Del"; onClicked: { Os.close(); menus.lockRequested() } }
                MenuRow { text: "Перезагрузить…"; onClicked: Os.confirm("Перезагрузить компьютер?", "Несохранённые данные в открытых программах будут потеряны.", "Перезагрузить", false, () => Os.run(["systemctl", "reboot"])) }
                MenuRow { text: "Выключить…"; onClicked: Os.confirm("Выключить компьютер?", "Несохранённые данные в открытых программах будут потеряны.", "Выключить", true, () => Os.run(["systemctl", "poweroff"])) }
            }
        }
    }

    // ===== питание =====
    Overlay {
        id: m2
        t: Os.panel === "power" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Glass {
            anchors.right: parent.right; anchors.rightMargin: 8
            y: 34 - 6 * (1 - m2.t)
            width: 230; height: c2.height + 12; radius: 12
            opacity: m2.t; scale: 0.95 + 0.05 * m2.t; transformOrigin: Item.TopRight
            MouseArea { anchors.fill: parent }
            Column {
                id: c2
                x: 6; y: 6; width: parent.width - 12
                MenuRow { text: "Заблокировать"; hint: "Super L"; onClicked: { Os.close(); menus.lockRequested() } }
                MenuRow { text: "Сон"; onClicked: { Os.close(); Os.run(["systemctl", "suspend"]) } }
                Rectangle { width: parent.width; height: 1; color: Theme.stroke }
                MenuRow { text: "Перезагрузить"; onClicked: Os.run(["systemctl", "reboot"]) }
                MenuRow { text: "Выключить"; danger: true; onClicked: Os.run(["systemctl", "poweroff"]) }
            }
        }
    }

    // ===== контекстное меню (рабочий стол, док) =====
    Overlay {
        id: ctx
        t: Os.panel === "ctx" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Glass {
            id: cbox
            x: Math.min(Os.menuX, ctx.width - width - 8)
            y: Math.min(Os.menuY, ctx.height - height - 8)
            width: 250; height: c3.height + 12; radius: 12
            opacity: ctx.t; scale: 0.92 + 0.08 * Theme.backOut(ctx.t); transformOrigin: Item.TopLeft
            MouseArea { anchors.fill: parent }
            Column {
                id: c3
                x: 6; y: 6; width: parent.width - 12
                Repeater {
                    model: Os.panel === "ctx" ? Os.menuItems : []
                    Item {
                        required property var modelData
                        width: c3.width; height: modelData.sep ? 9 : 28
                        Rectangle { visible: !!parent.modelData.sep; anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.stroke }
                        MenuRow { visible: !parent.modelData.sep; width: parent.width; text: parent.modelData.text || ""; danger: !!parent.modelData.danger; onClicked: Os.menuPick(parent.modelData.action) }
                    }
                }
            }
        }
    }

    // ===== диалог подтверждения / ввода =====
    Overlay {
        id: dlg
        t: Os.panel === "confirm" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        dim: true
        exclusiveKeys: true
        Connections {
            target: Os
            function onPanelChanged() { if (Os.panel === "confirm" && Os.dlgInput) { field.text = Os.dlgValue; field.forceActiveFocus(); field.selectAll() } }
        }
        Glass {
            anchors.centerIn: parent
            width: 380; height: dc.height + 40; radius: 18
            opacity: dlg.t; scale: 0.88 + 0.12 * Theme.backOut(dlg.t)
            MouseArea { anchors.fill: parent }
            Column {
                id: dc
                x: 22; y: 20; width: parent.width - 44; spacing: 12
                Image { anchors.horizontalCenter: parent.horizontalCenter; source: Theme.assets + "logo-app.svg"; sourceSize: Qt.size(96, 96); width: 48; height: 48 }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Os.dlgTitle; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold; wrapMode: Text.Wrap }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Os.dlgText; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; wrapMode: Text.Wrap; visible: text !== "" }
                Rectangle {
                    visible: Os.dlgInput
                    width: parent.width; height: 34; radius: 9; color: Theme.card; border.color: Theme.accent
                    TextInput {
                        id: field
                        anchors.fill: parent; anchors.margins: 9; verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; clip: true; selectionColor: Theme.accent
                        Keys.onReturnPressed: Os.dlgAccept(text)
                        Keys.onEscapePressed: Os.close()
                    }
                }
                Row {
                    spacing: 10; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle {
                        width: 150; height: 32; radius: 9; color: cm.containsMouse ? Theme.cardHi : Theme.card
                        Text { anchors.centerIn: parent; text: "Отмена"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13 }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: Os.close() }
                    }
                    Rectangle {
                        width: 150; height: 32; radius: 9; color: Os.dlgDanger ? Theme.red : Theme.blue
                        opacity: om.pressed ? 0.8 : 1
                        Text { anchors.centerIn: parent; text: Os.dlgOk; color: "white"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea { id: om; anchors.fill: parent; onClicked: Os.dlgAccept(field.text) }
                    }
                }
            }
        }
    }

    // ===== о системе =====
    Overlay {
        id: ab
        t: Os.panel === "about" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        dim: true
        Glass {
            anchors.centerIn: parent
            width: 400; height: 440; radius: 22
            opacity: ab.t; scale: 0.88 + 0.12 * Theme.backOut(ab.t)
            MouseArea { anchors.fill: parent }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 32; spacing: 8
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: Theme.assets + "logo-app.svg"; sourceSize: Qt.size(240, 240); width: 112; height: 112
                    rotation: (1 - ab.t) * -30
                }
                Item { width: 1; height: 4 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ssabitov OS"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 26; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Версия 0.5 «Sunset»" + (Os.isLive ? " · live" : ""); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
                Item { width: 1; height: 10 }
                Repeater {
                    model: [["Ядро", Os.about[0] || "…"], ["Процессор", Os.about[1] || "…"], ["Память", Os.about[2] || "…"], ["Диск", Os.about[3] || "…"], ["Графика", Os.about[4] || "—"], ["Оболочка", "Ssabitov Shell на Sway"]]
                    Row {
                        required property var modelData
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                        Text { width: 100; horizontalAlignment: Text.AlignRight; text: modelData[0]; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                        Text { width: 220; text: modelData[1]; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12; elide: Text.ElideRight }
                    }
                }
            }
        }
    }

    // ===== обои =====
    Overlay {
        id: wp
        t: Os.panel === "wall" ? 1 : 0
        Behavior on t { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        dim: true
        Glass {
            anchors.centerIn: parent
            width: Math.min(820, wp.width - 40); height: 500; radius: 22
            opacity: wp.t; scale: 0.9 + 0.1 * Theme.backOut(wp.t)
            MouseArea { anchors.fill: parent }
            Text { x: 24; y: 20; text: "Обои"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 22; font.weight: Font.Bold }
            Text { x: 24; y: 52; text: "Свои картинки кладите в папку «Изображения → Wallpapers»"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 20; y: 22; spacing: 8
                Repeater {
                    model: [{ t: "Открыть папку", a: "open" }, { t: "Обновить", a: "refresh" }, { t: "Готово", a: "close" }]
                    Rectangle {
                        required property var modelData
                        width: bt.width + 24; height: 30; radius: 9
                        color: modelData.a === "close" ? Theme.blue : (bm.containsMouse ? Theme.cardHi : Theme.card)
                        Text { id: bt; anchors.centerIn: parent; text: modelData.t; color: modelData.a === "close" ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                        MouseArea {
                            id: bm; anchors.fill: parent; hoverEnabled: true
                            onClicked: { if (modelData.a === "open") { Os.close(); Os.run(["ssabitov-run", "files", Os.home + "/Pictures/Wallpapers"]) } else if (modelData.a === "refresh") Os.refreshWallpapers(); else Os.close() }
                        }
                    }
                }
            }
            GridView {
                id: grid
                x: 20; y: 86; width: parent.width - 40; height: parent.height - 106
                cellWidth: width / 3; cellHeight: cellWidth * 9 / 16 + 10
                clip: true
                model: wp.t > 0 ? Os.wallpapers : []
                delegate: Item {
                    id: wc
                    required property var modelData
                    required property int index
                    width: grid.cellWidth; height: grid.cellHeight
                    readonly property bool cur: Os.wallpaper === modelData
                    opacity: Theme.clamp01(wp.t * 3 - index * 0.12)
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 14
                        color: "transparent"; border.width: wc.cur ? 3 : 0; border.color: Theme.blue
                        scale: wm.containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                        Image {
                            anchors.fill: parent; anchors.margins: 5
                            source: Os.wallThumb(wc.modelData) !== "" ? "file://" + Os.wallThumb(wc.modelData) : ""; sourceSize: Qt.size(320, 180)
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                        Rectangle {
                            visible: Os.isVideo(wc.modelData)
                            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 12
                            width: vl.width + 18; height: 22; radius: 11; color: "#99000000"
                            Text { id: vl; anchors.centerIn: parent; text: "▶ Видео"; color: "white"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                        }
                    }
                    MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; onClicked: Os.setWallpaper(wc.modelData) }
                }
            }
        }
    }
}
