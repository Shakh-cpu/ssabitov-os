// =====================================================================
//  История буфера обмена (Win+V, как в Windows): текст и картинки.
//  Клик/Enter — вставить в окно, где вы были; Delete — удалить запись.
//  Хранит cliphist (последние 200 записей), всё только на этом компьютере.
// =====================================================================
import Quickshell
import Quickshell.Io
import QtQuick

Overlay {
    id: cb
    t: Os.panel === "clipboard" ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.reduceMotion ? 1 : 200; easing.type: Easing.OutCubic } }
    ns: "ssabitov-clipboard"
    exclusiveKeys: true

    property var items: []          // {line, id, text, img}
    property string filter: ""
    property int sel: 0
    property string target: ""      // окно, куда вставлять
    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/ssabitov-clip"
    readonly property var shown: filter === "" ? items : items.filter(x => !x.img && x.text.toLowerCase().indexOf(filter.toLowerCase()) !== -1)

    Connections {
        target: Os
        function onPanelChanged() {
            if (Os.panel !== "clipboard") return
            const f = Os.windows.find(w => w.focused)
            cb.target = f ? (f.app || "") : ""
            cb.filter = ""; field.text = ""; cb.sel = 0
            lister.acc = []; lister.running = true
            field.forceActiveFocus()
        }
    }
    Process {
        id: lister
        property var acc: []
        command: ["sh", "-c", 'd="$1"; mkdir -p "$d"; chmod 700 "$d"; command -v cliphist >/dev/null || exit 0
            cliphist list 2>/dev/null | head -n 120 | while IFS= read -r l; do
              id=${l%%\t*}
              case "$l" in *"[[ binary data"*) [ -s "$d/$id.img" ] || printf "%s\\n" "$l" | cliphist decode > "$d/$id.img" 2>/dev/null ;; esac
              printf "%s\\n" "$l"
            done', "sh", cb.dir]
        stdout: SplitParser {
            onRead: data => {
                const tab = data.indexOf("\t")
                if (tab < 0) return
                const id = data.slice(0, tab), body = data.slice(tab + 1)
                const img = body.indexOf("[[ binary data") === 0
                lister.acc.push({ line: data, id: id, text: img ? body.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "") : body, img: img })
            }
        }
        onExited: cb.items = lister.acc.slice()
    }
    function paste(it) {
        if (!it) return
        const term = /foot|kitty|alacritty|terminal/i.test(cb.target)
        Os.close()
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist decode | wl-copy; sleep 0.18; command -v wtype >/dev/null && { if [ "$2" = 1 ]; then wtype -M ctrl -M shift -k v -m shift -m ctrl; else wtype -M ctrl -k v -m ctrl; fi; }', "sh", it.line, term ? "1" : "0"])
    }
    function remove(it) {
        if (!it) return
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete; rm -f "$2"', "sh", it.line, cb.dir + "/" + it.id + ".img"])
        cb.items = cb.items.filter(x => x.id !== it.id)
        cb.sel = Math.min(cb.sel, Math.max(0, cb.shown.length - 1))
    }
    function wipe() {
        Quickshell.execDetached(["sh", "-c", 'cliphist wipe; rm -rf "$1"', "sh", cb.dir])
        cb.items = []
    }

    Glass {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 110 + 16 * (1 - cb.t)
        width: 430; height: Math.min(560, parent.height - 170)
        radius: 20
        opacity: cb.t
        scale: 0.96 + 0.04 * cb.t
        transformOrigin: Item.Bottom
        MouseArea { anchors.fill: parent }

        Item {
            id: top
            width: parent.width; height: 52
            Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "Буфер обмена"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.Bold }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                visible: cb.items.length > 0
                width: wl.width + 22; height: 28; radius: 14; color: wma.containsMouse ? Theme.cardHi : Theme.card
                Text { id: wl; anchors.centerIn: parent; text: "Очистить всё"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
                MouseArea { id: wma; anchors.fill: parent; hoverEnabled: true; onClicked: cb.wipe() }
            }
        }
        Rectangle {
            id: fieldBox
            anchors.top: top.bottom; x: 12; width: parent.width - 24; height: 34; radius: 10
            color: Theme.card
            Image { x: 10; anchors.verticalCenter: parent.verticalCenter; source: Theme.icon("search"); sourceSize: Qt.size(32, 32); width: 14; height: 14; opacity: 0.7 }
            TextInput {
                id: field
                x: 32; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter
                color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; clip: true; selectionColor: Theme.accent
                onTextChanged: { cb.filter = text; cb.sel = 0 }
                Keys.onEscapePressed: { if (text !== "") text = ""; else Os.close() }
                Keys.onReturnPressed: cb.paste(cb.shown[cb.sel])
                Keys.onEnterPressed: cb.paste(cb.shown[cb.sel])
                Keys.onUpPressed: cb.sel = Math.max(0, cb.sel - 1)
                Keys.onDownPressed: cb.sel = Math.min(cb.shown.length - 1, cb.sel + 1)
                Keys.onDeletePressed: e => { if (text === "") cb.remove(cb.shown[cb.sel]); else e.accepted = false }
            }
            Text { x: 32; anchors.verticalCenter: parent.verticalCenter; visible: field.text === ""; text: "Поиск по истории"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
        }

        ListView {
            id: list
            anchors { top: fieldBox.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: hint.top; leftMargin: 10; rightMargin: 10 }
            clip: true; spacing: 6
            model: cb.shown
            currentIndex: cb.sel
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: it
                required property var modelData
                required property int index
                readonly property bool cur: index === cb.sel
                width: list.width
                height: modelData.img ? 118 : Math.min(84, Math.max(46, txt.implicitHeight + 24))
                radius: 12
                color: cur ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : (ma.containsMouse ? Theme.cardHi : Theme.card)
                border.color: cur ? Theme.accent : "transparent"; border.width: 1
                Text {
                    id: txt
                    visible: !it.modelData.img
                    x: 14; y: 12; width: parent.width - 52
                    text: it.modelData.text; textFormat: Text.PlainText
                    color: Theme.fg; font.family: Theme.font; font.pixelSize: 13
                    wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight
                }
                Image {
                    visible: it.modelData.img
                    x: 10; y: 10; width: parent.width - 56; height: parent.height - 20
                    source: it.modelData.img ? "file://" + cb.dir + "/" + it.modelData.id + ".img" : ""
                    fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignLeft
                    asynchronous: true; cache: false; sourceSize: Qt.size(520, 220)
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onEntered: cb.sel = it.index; onClicked: cb.paste(it.modelData) }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 8; anchors.top: parent.top; anchors.topMargin: 8
                    width: 26; height: 26; radius: 13
                    visible: ma.containsMouse || xm.containsMouse || it.cur
                    color: xm.containsMouse ? Theme.red : Theme.cardHi
                    Text { anchors.centerIn: parent; text: "✕"; color: xm.containsMouse ? "white" : Theme.dim; font.pixelSize: 11 }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: cb.remove(it.modelData) }
                }
            }
        }
        Column {
            anchors.centerIn: list
            visible: cb.shown.length === 0
            spacing: 6
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: cb.filter === "" ? "Здесь пока пусто" : "Ничего не найдено"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; width: 300; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "Скопируйте текст или картинку (Ctrl+C) — они появятся здесь. Win+V открывает историю в любой программе."
                color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
            }
        }
        Text {
            id: hint
            anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
            text: "Enter — вставить · ↑↓ — выбор · Delete — удалить · Esc — закрыть"
            color: Theme.faint; font.family: Theme.font; font.pixelSize: 11
        }
    }
}
