// Контекстное меню внутри окна: popup(x, y, [{text, icon, action, danger, sep, disabled, key}])
import QtQuick

Item {
    id: m
    anchors.fill: parent
    z: 1000
    visible: shown || box.opacity > 0
    property bool shown: false
    property var items: []
    function popup(x, y, list) {
        items = list
        box.x = Math.max(6, Math.min(x, width - box.width - 6))
        box.y = Math.max(6, Math.min(y, height - box.height - 6))
        shown = true
    }
    function close() { shown = false }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; enabled: m.shown; onPressed: m.close() }
    Rectangle {
        id: box
        width: 236; height: col.height + 10; radius: 10
        color: Theme.light ? "#f8f8fa" : "#2c2d36"
        border.color: Theme.stroke
        opacity: m.shown ? 1 : 0; scale: m.shown ? 1 : 0.94
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
        Column {
            id: col; x: 5; y: 5; width: parent.width - 10
            Repeater {
                model: m.items
                Item {
                    id: it
                    required property var modelData
                    width: col.width; height: modelData.sep ? 9 : 28
                    Rectangle { visible: !!it.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.sep }
                    Rectangle {
                        visible: !it.modelData.sep; anchors.fill: parent; radius: 6
                        color: ma.containsMouse && !it.modelData.disabled ? (it.modelData.danger ? Theme.red : Theme.accent) : "transparent"
                        Glyph { id: gi; x: 8; anchors.verticalCenter: parent.verticalCenter; name: it.modelData.icon || ""; size: 15; color: ma.containsMouse && !it.modelData.disabled ? "white" : (it.modelData.danger ? Theme.red : Theme.dim) }
                        Text { x: 32; anchors.verticalCenter: parent.verticalCenter; text: it.modelData.text || ""; font.family: Theme.font; font.pixelSize: 13
                            color: it.modelData.disabled ? Theme.faint : (ma.containsMouse ? "white" : (it.modelData.danger ? Theme.red : Theme.fg)) }
                        Text { anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; text: it.modelData.key || ""; font.family: Theme.font; font.pixelSize: 11; color: ma.containsMouse ? "#ddffffff" : Theme.faint }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !it.modelData.disabled
                            onClicked: { m.close(); if (it.modelData.action) it.modelData.action() } }
                    }
                }
            }
        }
    }
}
