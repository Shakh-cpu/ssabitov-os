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
    AppWindow {
        id: win
        appTitle: "Настройки"
        w0: 1100
        h0: 720
        overlayBar: true
        ctrlRight: true
        cornerRad: 22
        bgColor: Sys.winBg

        readonly property var pages: Sys.pageDefs
        property string query: ""
        readonly property var shown: pages.filter(p => p.group ? query === "" : (query === "" || (p.t + " " + p.k).toLowerCase().indexOf(query.toLowerCase()) !== -1))
        function pageFile(id) {
            const m = { wifi: "PageNetwork", bt: "PageBluetooth", sound: "PageSound", display: "PageDisplay", appearance: "PageAppearance", desktop: "PageDesktop",
                        notif: "PageNotif", energy: "PageEnergy", user: "PageUser", lang: "PageLang", time: "PageTime", security: "PageSecurity",
                        keyboard: "PageKeyboard", mouse: "PageMouse", shortcuts: "PageShortcuts", defaults: "PageDefaults", apps: "PageApps",
                        games: "PageGames", storage: "PageStorage", updates: "PageUpdates", about: "PageAbout" }
            return (m[id] || "PageAbout") + ".qml"
        }

        // ---------- логотип в шапке ----------
        Row {
            id: brand
            x: 24; y: 10; spacing: 12
            Image {
                source: Theme.assets + "logo-app.svg"; sourceSize: Qt.size(96, 96); width: 44; height: 44; smooth: true
                anchors.verticalCenter: parent.verticalCenter
                NumberAnimation on rotation { from: -25; to: 0; duration: 700; easing.type: Easing.OutBack }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "Ssabitov"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 21; font.weight: Font.Bold }
                Text { text: "Настройки"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
            }
        }

        // ---------- боковая панель ----------
        Rectangle {
            id: side
            x: 14; y: 70; width: 282; height: parent.height - 70 - 14
            radius: 20
            color: Sys.panelBg
            border.width: 1; border.color: Sys.cardLine

            // карточка пользователя
            Rectangle {
                id: me
                x: 10; y: 10; width: parent.width - 20; height: 84; radius: 16
                color: um.containsMouse ? "#22ffffff" : "#12ffffff"
                border.width: 1; border.color: Sys.cardLine
                Behavior on color { ColorAnimation { duration: 140 } }
                Rectangle {
                    id: av
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 62; height: 62; radius: 31
                    gradient: Gradient { GradientStop { position: 0; color: "#7a1218" } GradientStop { position: 1; color: "#14080a" } }
                    border.width: 1; border.color: "#33ff5a5a"
                    Image { anchors.centerIn: parent; source: Theme.assets + "logo-mark.svg"; sourceSize: Qt.size(120, 90); width: 38; height: 28; smooth: true }
                }
                Column {
                    x: 86; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 86 - 34
                    spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; text: Sys.realName || Sys.user; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.DemiBold }
                    Text { text: "Учётная запись Ssabitov"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                }
                Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "›"; color: Theme.dim; font.pixelSize: 24 }
                MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; onClicked: Sys.page = "user" }
            }
            // поиск
            Rectangle {
                id: searchBox
                x: 10; anchors.top: me.bottom; anchors.topMargin: 10
                width: parent.width - 20; height: 42; radius: 13
                color: "#14ffffff"
                border.color: si.activeFocus ? Theme.accent : Sys.cardLine; border.width: si.activeFocus ? 2 : 1
                Image { x: 14; anchors.verticalCenter: parent.verticalCenter; source: Theme.assets + "icons/search.svg"; sourceSize: Qt.size(40, 40); width: 18; height: 18; opacity: 0.85 }
                TextInput {
                    id: si
                    x: 44; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; clip: true; selectionColor: Theme.accent
                    onTextChanged: { win.query = text; const f = win.shown.filter(p => !p.group); if (text !== "" && f.length > 0) Sys.page = f[0].id }
                    Keys.onEscapePressed: text = ""
                }
                Text { x: 44; anchors.verticalCenter: parent.verticalCenter; visible: si.text === ""; text: "Поиск"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 15 }
            }
            ListView {
                id: nav
                anchors.top: searchBox.bottom; anchors.topMargin: 6
                anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                x: 10; width: parent.width - 20
                clip: true; boundsBehavior: Flickable.StopAtBounds
                model: win.shown
                currentIndex: win.shown.findIndex(p => p.id === Sys.page)
                highlightFollowsCurrentItem: true
                highlightMoveDuration: Theme.normal
                highlightMoveVelocity: -1
                highlight: Rectangle {
                    radius: 12
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(Theme.accent, 1.12) } GradientStop { position: 1; color: Qt.darker(Theme.accent, 1.12) } }
                    border.width: 1; border.color: "#44ffffff"
                    width: nav.width; height: 40
                }
                delegate: Item {
                    id: it
                    required property var modelData
                    readonly property bool cur: Sys.page === modelData.id
                    width: nav.width; height: modelData.group ? 34 : 40
                    Text { visible: !!it.modelData.group; x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; text: it.modelData.group || ""; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
                    Rectangle {
                        visible: !it.modelData.group && !it.cur && nm.containsMouse
                        anchors.fill: parent; radius: 12; color: "#14ffffff"
                    }
                    Rectangle {
                        visible: !it.modelData.group
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30; radius: 9
                        gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(it.modelData.c || "#888", 1.2) } GradientStop { position: 1; color: Qt.darker(it.modelData.c || "#888", 1.15) } }
                        border.width: 1; border.color: "#2effffff"
                        scale: it.cur ? 1.06 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                        Image { anchors.centerIn: parent; source: it.modelData.i ? Theme.iconW(it.modelData.i) : ""; sourceSize: Qt.size(40, 40); width: 17; height: 17; smooth: true }
                    }
                    Text {
                        visible: !it.modelData.group
                        x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 56; elide: Text.ElideRight
                        text: it.modelData.t || ""
                        color: it.cur ? "white" : Theme.fg
                        font.family: Theme.font; font.pixelSize: 15; font.weight: it.cur ? Font.DemiBold : Font.Normal
                    }
                    MouseArea { id: nm; anchors.fill: parent; enabled: !it.modelData.group; hoverEnabled: true; onClicked: Sys.page = it.modelData.id }
                }
            }
        }

        // ---------- содержимое ----------
        Item {
            id: content
            anchors.left: side.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.leftMargin: 6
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

        // ---------- выбор картинки (обои) ----------
        ImageChooser { id: imgChooser; anchors.fill: parent; Component.onCompleted: Sys.imageChooser = imgChooser }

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
                const p = anchor.mapToItem(picker, 0, anchor.height + 4)
                items = model; cur = current; cb = callback
                list.width = Math.max(anchor.width, 200)
                list.x = Math.max(10, Math.min(p.x, picker.width - list.width - 10))
                const h = Math.min(320, model.length * 30 + 10)
                list.height = h
                list.y = p.y + h > picker.height - 10 ? p.y - anchor.height - 8 - h : p.y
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
