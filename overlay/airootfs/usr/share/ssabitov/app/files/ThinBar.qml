// Тонкая полоса прокрутки справа: видна, только когда список длиннее окна; при наведении и прокрутке ярче
import QtQuick
import QtQuick.Controls.Basic

ScrollBar {
    id: sb
    implicitWidth: 8
    policy: ScrollBar.AsNeeded
    minimumSize: 0.08
    padding: 1
    visible: size < 0.999
    background: Item {}
    contentItem: Rectangle {
        implicitWidth: 5
        radius: 3
        color: sb.pressed ? "#c3cae0" : "#8791ad"
        opacity: sb.pressed ? 0.95 : (sb.active || sb.hovered) ? 0.8 : 0.38
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }
}
