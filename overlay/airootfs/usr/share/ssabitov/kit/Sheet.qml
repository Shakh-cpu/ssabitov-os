// Диалог поверх окна (ввод имени, подтверждение)
import QtQuick

Item {
    id: d
    anchors.fill: parent
    z: 900
    visible: shown || card.opacity > 0
    property bool shown: false
    property string title: ""
    property string text: ""
    property string okText: "OK"
    property bool danger: false
    property bool input: false
    property alias value: fld.text
    property var onOk: null
    function ask(t, txt, ok, isDanger, withInput, initial, cb) {
        title = t; text = txt; okText = ok; danger = isDanger; input = withInput; fld.text = initial || ""; onOk = cb; shown = true
        if (withInput) { fld.input.forceActiveFocus(); fld.input.selectAll() }
    }
    function accept() { shown = false; if (onOk) onOk(fld.text) }
    onShownChanged: if (!shown && parent) parent.forceActiveFocus()
    function selectRange(a, b) { fld.input.forceActiveFocus(); fld.input.select(a, b) }
    Rectangle { anchors.fill: parent; color: "#55000000"; opacity: d.shown ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        MouseArea { anchors.fill: parent; enabled: d.shown; onClicked: d.shown = false } }
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter; y: d.shown ? parent.height * 0.22 : parent.height * 0.18
        width: 340; height: cc.height + 36; radius: 14
        color: Theme.light ? "#fbfbfd" : "#2c2d36"; border.color: Theme.stroke
        opacity: d.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on y { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
        Column {
            id: cc; x: 18; y: 18; width: parent.width - 36; spacing: 12
            Text { width: parent.width; text: d.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
            Text { width: parent.width; visible: d.text !== ""; text: d.text; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; wrapMode: Text.Wrap }
            SearchFieldPlain { id: fld; visible: d.input; width: parent.width; onAccepted: d.accept() }
            Row {
                anchors.right: parent.right; spacing: 8
                Btn { text: "Отмена"; onClicked: d.shown = false }
                Btn { text: d.okText; primary: !d.danger; danger: d.danger; onClicked: d.accept() }
            }
        }
    }
    Keys.onEscapePressed: shown = false
}
