// Alt+Tab: миниатюры открытых окон. Держите Alt и жмите Tab, отпустите Alt — переход
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: sw
    property real t: Os.panel === "switcher" ? 1 : 0
    Behavior on t { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: t > 0.002
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ssabitov-switcher"
    WlrLayershell.keyboardFocus: Os.panel === "switcher" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    // сначала активное окно, затем остальные, свёрнутые — в конце
    property var wins: []
    property int idx: 0
    property bool pending: false
    function open(step) {
        if (Os.panel === "switcher") { idx = (idx + step + wins.length) % wins.length; return }
        if (pending) return
        const list = Os.windows.slice().sort((a, b) => (b.focused - a.focused) || (a.min - b.min))
        if (list.length === 0) { Os.toast("Нет открытых окон"); return }
        pending = true
        Os.snap(() => {                          // сначала снимок экрана, потом показываем
            sw.pending = false
            sw.wins = list
            sw.idx = list.length > 1 ? (step > 0 ? 1 : list.length - 1) : 0
            Os.show("switcher"); keys.forceActiveFocus()
        })
    }
    function commit() {
        if (Os.panel !== "switcher") return
        const w = wins[idx]; Os.close()
        if (w) Os.focusWindow(w)
    }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.25 * sw.t }
    MouseArea { anchors.fill: parent; onClicked: Os.close() }
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) { sw.open(1); e.accepted = true }
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) { sw.open(-1); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) sw.commit()
            else if (e.key === Qt.Key_Escape) Os.close()
            else if (e.key === Qt.Key_Q || e.key === Qt.Key_W) { const w = sw.wins[sw.idx]; if (w) { Os.closeWindow(w.id); sw.wins = sw.wins.filter(x => x.id !== w.id); if (sw.wins.length === 0) Os.close(); else sw.idx = Math.min(sw.idx, sw.wins.length - 1) } }
        }
        Keys.onReleased: e => { if (e.key === Qt.Key_Alt || !(e.modifiers & Qt.AltModifier)) sw.commit() }
    }

    readonly property int cardW: Math.min(300, (width - 140) / Math.max(1, Math.min(wins.length, 5)) - 14)
    readonly property int cardH: cardW * 0.62 + 44
    Glass {
        anchors.centerIn: parent
        width: Math.min(sw.width - 60, row.width + 36); height: sw.cardH + 36; radius: 24
        opacity: sw.t; scale: 0.92 + 0.08 * Theme.backOut(sw.t)
        Flickable {
            anchors.fill: parent; anchors.margins: 18
            contentWidth: row.width; clip: true; interactive: false
            contentX: Math.max(0, Math.min(contentWidth - width, sw.idx * (sw.cardW + 14) - width / 2 + sw.cardW / 2))
            Behavior on contentX { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Row {
                id: row
                spacing: 14
                Repeater {
                    model: sw.t > 0 ? sw.wins : []
                    Item {
                        id: c
                        required property var modelData
                        required property int index
                        readonly property bool cur: index === sw.idx
                        readonly property var a: Os.appById(modelData.app, modelData.title)
                        width: sw.cardW; height: sw.cardH
                        Rectangle {
                            anchors.fill: parent; radius: 16
                            color: c.cur ? Theme.cardHi : "transparent"
                            border.color: c.cur ? Theme.accent : "transparent"; border.width: 2
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        WinThumb {
                            x: 10; y: 10; width: parent.width - 20; height: parent.height - 52
                            win: c.modelData
                            scale: c.cur ? 1 : 0.96
                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                            width: parent.width - 20; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: (c.modelData.min ? "Свёрнуто · " : "") + (c.modelData.title || (c.a ? c.a.name : c.modelData.app))
                            color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: c.cur ? Font.DemiBold : Font.Normal
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: sw.idx = c.index; onClicked: { sw.idx = c.index; sw.commit() } }
                    }
                }
            }
        }
    }
}
