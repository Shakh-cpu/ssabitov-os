// Всплывающие уведомления справа сверху
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: tw
    screen: Quickshell.screens[0]
    visible: Os.popups.length > 0 || col.children.length > 1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ssabitov-toasts"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins { top: 38 }
    implicitWidth: 380
    implicitHeight: Math.max(10, col.height + 10)
    color: "transparent"
    Column {
        id: col
        x: 10; width: 360; spacing: 10
        move: Transition { NumberAnimation { properties: "y"; duration: 260; easing.type: Easing.OutCubic } }
        Repeater {
            model: Os.popups
            Item {
                id: card
                required property var modelData
                width: 360; height: 76
                property real t: 0
                Component.onCompleted: t = 1
                Behavior on t { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
                transform: Translate { x: (1 - card.t) * 380 }
                opacity: Math.min(1, card.t * 1.5)
                Glass {
                    anchors.fill: parent; radius: 18
                    AppIcon {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; size: 40
                        icon: card.modelData.icon && card.modelData.icon.indexOf("/") === -1 && card.modelData.icon.indexOf(":") === -1 ? card.modelData.icon : ""
                        logo: !card.modelData.icon
                        label: card.modelData.app
                        visible: !(card.modelData.icon && (card.modelData.icon.startsWith("/") || card.modelData.icon.startsWith("file:") || card.modelData.icon.startsWith("image:")))
                    }
                    Image {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40
                        visible: !!card.modelData.icon && (card.modelData.icon.startsWith("/") || card.modelData.icon.startsWith("file:") || card.modelData.icon.startsWith("image:"))
                        source: !visible ? "" : (card.modelData.icon.startsWith("/") ? "file://" + card.modelData.icon : card.modelData.icon)
                        sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectCrop
                    }
                    Column {
                        x: 66; width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: card.modelData.app.toUpperCase(); color: Theme.faint; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.6 }
                        Text { text: card.modelData.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
                        Text { visible: text !== ""; text: card.modelData.body; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; elide: Text.ElideRight; width: parent.width; maximumLineCount: 1 }
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; id: cm; onClicked: { Os.dismissPopup(card.modelData.id); Os.show("notif") } }
                    Rectangle {
                        visible: cm.containsMouse
                        x: -6; y: -6; width: 20; height: 20; radius: 10; color: "#e6303340"; border.color: Theme.stroke
                        Text { anchors.centerIn: parent; text: "×"; color: Theme.fg; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: Os.dismissPopup(card.modelData.id) }
                    }
                }
            }
        }
    }
}
