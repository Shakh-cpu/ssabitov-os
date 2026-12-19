// «Этот компьютер»: оперативная память, все диски и разделы, свободное место; подключить/извлечь съёмные
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: dp
    property var disks: []
    property real ramTotal: 0
    property real ramUsed: 0
    property bool loaded: false

    function load() {
        if (App.sandboxed) {
            App.portal("disks", "")
            poll.n = 0; poll.start()
        } else {
            App.q("ssabitov-disks", out => { try { dp.disks = JSON.parse(out.join("")); dp.loaded = true } catch (e) { dp.loaded = true } })
        }
        App.q('awk \'/MemTotal/{t=$2} /MemAvailable/{a=$2} END{print t*1024, (t-a)*1024}\' /proc/meminfo', out => {
            const a = (out[0] || "0 0").split(" "); dp.ramTotal = +a[0] || 0; dp.ramUsed = +a[1] || 0
        })
    }
    Timer {
        id: poll; interval: 350; repeat: true; property int n: 0
        onTriggered: {
            n++
            App.query(["cat", "--", App.runtime + "/ssabitov-portal/disks.json"], (out, code) => {
                if (code === 0 && out.length) { try { dp.disks = JSON.parse(out.join("")); dp.loaded = true; poll.stop() } catch (e) {} }
                else if (n > 12) { dp.loaded = true; poll.stop() }
            })
        }
    }
    Timer { interval: 5000; running: dp.visible; repeat: true; onTriggered: dp.load() }
    onVisibleChanged: if (visible) load()
    Component.onCompleted: if (visible) load()

    function icon(d) { return d.removable ? "usb_flash_drive_outline" : "harddisk" }
    function diskUsed(d) { let u = 0; for (const p of d.parts) u += p.used; return u }

    Flickable {
        ScrollBar.vertical: ThinBar {}
        anchors.fill: parent
        contentHeight: col.height + 40; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            x: 24; y: 20; width: Math.min(parent.width - 48, 860); spacing: 14

            Text { text: "Этот компьютер"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 24; font.weight: Font.Bold }

            // оперативная память
            Rectangle {
                width: parent.width; height: 84; radius: 16; color: Theme.card; border.color: Theme.sep; border.width: 1
                Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48; radius: 13; color: "#8e5cf0"
                    Glyph { anchors.centerIn: parent; name: "memory"; size: 26; color: "white" } }
                Column {
                    x: 80; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; spacing: 7
                    Row { width: parent.width
                        Text { text: "Оперативная память"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; width: parent.width - rt.width }
                        Text { id: rt; text: App.humanSize(dp.ramUsed) + " из " + App.humanSize(dp.ramTotal); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 } }
                    Bar { width: parent.width; frac: dp.ramTotal > 0 ? dp.ramUsed / dp.ramTotal : 0; tint: "#8e5cf0" }
                }
            }

            Text { text: "Диски и устройства"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.DemiBold; topPadding: 6 }
            Text { visible: dp.loaded && dp.disks.length === 0; text: "Диски не найдены"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
            Text { visible: !dp.loaded; text: "Поиск устройств…"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }

            Repeater {
                model: dp.disks
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    width: col.width; height: head.height + parts.height + 28; radius: 16
                    color: Theme.card; border.color: Theme.sep; border.width: 1
                    opacity: 0; scale: 0.97
                    Component.onCompleted: ci.start()
                    SequentialAnimation { id: ci
                        PauseAnimation { duration: 60 * card.index }
                        ParallelAnimation {
                            NumberAnimation { target: card; property: "opacity"; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
                            NumberAnimation { target: card; property: "scale"; to: 1; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.3 } } }
                    Row {
                        id: head; x: 16; y: 14; spacing: 14; height: 52
                        Rectangle { width: 48; height: 48; radius: 13; color: card.modelData.removable ? "#ff9f0a" : "#2f6bff"
                            Glyph { anchors.centerIn: parent; name: dp.icon(card.modelData); size: 26; color: "white" } }
                        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 3
                            Text { text: card.modelData.model + (card.modelData.removable ? " · съёмный" : ""); color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Text { text: App.humanSize(card.modelData.size) + " · " + card.modelData.path; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
                    }
                    Column {
                        id: parts; x: 16; y: head.y + head.height + 10; width: parent.width - 32; spacing: 8
                        Repeater {
                            model: card.modelData.parts
                            Rectangle {
                                id: pr
                                required property var modelData
                                width: parts.width; height: 66; radius: 12; color: pm.containsMouse && modelData.mount !== "" ? Theme.hover : Theme.cardHi
                                Behavior on color { ColorAnimation { duration: Theme.fast } }
                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onDoubleClicked: if (pr.modelData.mount !== "") Fm.go(pr.modelData.mount) }
                                Column {
                                    x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28 - btns.width; spacing: 7
                                    Row { width: parent.width; spacing: 8
                                        Text { text: pr.modelData.name + (pr.modelData.fstype !== "" ? "  ·  " + pr.modelData.fstype : ""); color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width - fr.width - 8 }
                                        Text { id: fr; text: pr.modelData.mount !== "" ? App.humanSize(pr.modelData.avail) + " свободно из " + App.humanSize(pr.modelData.size) : App.humanSize(pr.modelData.size) + " · не подключён"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
                                    Bar { visible: pr.modelData.mount !== ""; width: parent.width; frac: pr.modelData.size > 0 ? pr.modelData.used / pr.modelData.size : 0; tint: frac > 0.9 ? "#ff453a" : Theme.accent }
                                    Text { visible: pr.modelData.mount === ""; text: pr.modelData.path; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11 }
                                }
                                Row {
                                    id: btns; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    Btn { visible: pr.modelData.mount !== ""; text: "Открыть"; onClicked: Fm.go(pr.modelData.mount) }
                                    Btn { visible: pr.modelData.mount === "" && card.modelData.removable; text: "Подключить"; primary: true; onClicked: { App.portal("mount", pr.modelData.path); remount.restart() } }
                                    Btn { visible: pr.modelData.mount !== "" && card.modelData.removable && pr.modelData.mount.indexOf("/run/media") === 0; text: "Извлечь"; onClicked: { App.portal("unmount", pr.modelData.path); remount.restart() } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Timer { id: remount; interval: 1800; onTriggered: dp.load() }

    component Bar: Item {
        property real frac: 0
        property color tint: Theme.accent
        height: 7
        Rectangle { anchors.fill: parent; radius: 3.5; color: Theme.track }
        Rectangle {
            height: parent.height; radius: 3.5; color: parent.tint
            width: Math.max(parent.frac > 0 ? 7 : 0, parent.width * Math.min(1, parent.frac))
            Behavior on width { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
        }
    }
}
