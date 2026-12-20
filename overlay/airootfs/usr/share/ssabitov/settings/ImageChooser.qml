// Выбор картинки (обои): папки слева, картинки плиткой — нажал и готово.
// Открывается поверх окна «Настроек»: Sys.imageChooser.open(путь => ...)
import QtQuick
import QtQuick.Controls.Basic

Item {
    id: ic
    visible: false
    z: 110
    property string dir: ""
    property string picked: ""
    property var entries: []
    property bool loading: false
    property var cb: null
    property bool videos: false        // показывать и видео (для видеообоев)
    property var thumbs: ({})
    readonly property var places: [
        { t: "Изображения", p: Sys.home + "/Pictures" },
        { t: "Обои", p: Sys.home + "/Pictures/Wallpapers" },
        { t: "Загрузки", p: Sys.home + "/Downloads" },
        { t: "Рабочий стол", p: Sys.home + "/Desktop" },
        { t: "Документы", p: Sys.home + "/Documents" },
        { t: "Домашняя папка", p: Sys.home },
        { t: "Системные обои", p: "/usr/share/backgrounds/ssabitov" }
    ]
    function open(callback) {
        cb = callback; picked = ""
        visible = true
        go(dir !== "" ? dir : Sys.home + "/Pictures")
    }
    function go(d) {
        dir = d; picked = ""; loading = true
        Sys.query(["sh", "-c", 'cd "$1" 2>/dev/null || exit 0; find . -maxdepth 1 -mindepth 1 ! -name ".*" \\( -type d -printf "D\\t%f\\n" -o -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.gif" \\) -printf "F\\t%f\\n" \\) | LC_ALL=C sort -f; if [ "$2" = 1 ]; then find . -maxdepth 1 -type f \\( -iname "*.mp4" -o -iname "*.webm" -o -iname "*.mkv" -o -iname "*.mov" -o -iname "*.m4v" \\) -printf "%f\\n" | LC_ALL=C sort -f | while IFS= read -r v; do t=$(ssabitov-thumb "$1/$v" | cut -f2); printf "V\\t%s\\t%s\\n" "$v" "$t"; done; fi', "sh", dir, videos ? "1" : "0"],
            out => {
                const r = [], th = {}
                for (const l of out) {
                    const p = l.split("\t")
                    if (p.length < 2) continue
                    if (p[0] === "V") { r.push({ dir: false, name: p[1], video: true }); th[p[1]] = p[2] || "" }
                    else r.push({ dir: p[0] === "D", name: p[1] })
                }
                ic.thumbs = th
                ic.entries = r; ic.loading = false
            })
    }
    function up() { if (dir !== "/" && dir !== "") go(dir.replace(/\/[^\/]+\/?$/, "") || "/") }
    function done() { if (picked === "") return; visible = false; if (cb) cb(dir + "/" + picked) }

    MouseArea { anchors.fill: parent; onClicked: ic.visible = false; onWheel: {} }
    Rectangle { anchors.fill: parent; color: "#66000000" }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: Math.min(parent.width - 60, 900); height: Math.min(parent.height - 60, 580)
        radius: 14
        color: Theme.light ? "#f6f6f9" : "#23252f"
        border.color: Theme.stroke
        scale: ic.visible ? 1 : 0.95
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }   // клики внутри не закрывают окно

        // ----- левая колонка: места -----
        Column {
            id: side
            x: 10; y: 12; width: 168; spacing: 2
            Text { text: "Места"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; leftPadding: 8; bottomPadding: 4 }
            Repeater {
                model: ic.places
                Rectangle {
                    required property var modelData
                    width: side.width; height: 30; radius: 7
                    color: ic.dir === modelData.p ? Theme.accent : (pm.containsMouse ? Theme.hover : "transparent")
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: ic.dir === modelData.p ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: ic.go(modelData.p) }
                }
            }
        }
        Rectangle { x: 188; y: 12; width: 1; height: parent.height - 24; color: Theme.stroke }

        // ----- верх: путь и «вверх» -----
        Item {
            id: top
            x: 200; y: 12; width: parent.width - 212; height: 30
            Rectangle {
                id: upb; width: 30; height: 28; radius: 7; color: ub.containsMouse ? Theme.cardHi : Theme.card; border.color: Theme.stroke
                Text { anchors.centerIn: parent; text: "↑"; color: Theme.fg; font.pixelSize: 15 }
                MouseArea { id: ub; anchors.fill: parent; hoverEnabled: true; onClicked: ic.up() }
            }
            Text {
                x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40
                elide: Text.ElideMiddle; text: ic.dir; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
            }
        }

        // ----- плитки -----
        GridView {
            ScrollBar.vertical: ThinBar {}
            id: gv
            x: 200; y: 52; width: parent.width - 212; height: parent.height - 52 - 56
            clip: true
            cellWidth: Math.floor(width / Math.max(2, Math.floor(width / 170)))
            cellHeight: Math.round(cellWidth * 0.78) + 26
            model: ic.entries
            cacheBuffer: 400
            delegate: Item {
                required property var modelData
                width: gv.cellWidth; height: gv.cellHeight
                readonly property bool sel: !modelData.dir && ic.picked === modelData.name
                Rectangle {
                    anchors.fill: parent; anchors.margins: 5; radius: 10
                    color: sel ? Theme.accent : (tm.containsMouse ? Theme.hover : "transparent")
                    Rectangle {
                        x: 5; y: 5; width: parent.width - 10; height: parent.height - 31; radius: 7
                        color: Theme.card; clip: true
                        Image {
                            visible: !modelData.dir
                            anchors.fill: parent
                            source: modelData.dir ? "" : modelData.video ? (ic.thumbs[modelData.name] ? "file://" + ic.thumbs[modelData.name] : "") : "file://" + ic.dir + "/" + modelData.name
                            sourceSize: Qt.size(240, 170)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true; cache: false
                        }
                        Image {
                            visible: modelData.dir; anchors.centerIn: parent; width: 40; height: 40
                            source: Theme.iconW("folder"); sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectFit
                        }
                    }
                    Text {
                        x: 6; y: parent.height - 22; width: parent.width - 12
                        elide: Text.ElideMiddle; horizontalAlignment: Text.AlignHCenter
                        text: modelData.name; color: sel ? "white" : Theme.fg; font.family: Theme.font; font.pixelSize: 11
                    }
                    MouseArea {
                        id: tm; anchors.fill: parent; hoverEnabled: true
                        onClicked: { if (modelData.dir) ic.go(ic.dir + "/" + modelData.name); else ic.picked = modelData.name }
                        onDoubleClicked: if (!modelData.dir) { ic.picked = modelData.name; ic.done() }
                    }
                }
            }
            Text {
                visible: !ic.loading && ic.entries.length === 0
                anchors.centerIn: parent; text: ic.videos ? "Здесь нет картинок и видео" : "Здесь нет картинок"
                color: Theme.faint; font.family: Theme.font; font.pixelSize: 13
            }
        }

        // ----- низ: выбранный файл и кнопки -----
        Item {
            x: 200; y: parent.height - 48; width: parent.width - 212; height: 36
            Text {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width - 220
                elide: Text.ElideMiddle; text: ic.picked !== "" ? ic.picked : "Выберите картинку (двойной клик — сразу установить)"
                color: ic.picked !== "" ? Theme.fg : Theme.faint; font.family: Theme.font; font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Btn { text: "Отмена"; onClicked: ic.visible = false }
                Btn { text: "Установить обои"; primary: true; disabled: ic.picked === ""; onClicked: ic.done() }
            }
        }
    }
    Keys.onEscapePressed: ic.visible = false
}
