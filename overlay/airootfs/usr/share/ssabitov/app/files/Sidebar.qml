// Боковая панель: избранное, места, диски
import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: sb
    color: Theme.light ? "#e3e6ec" : "#0f1216"
    property string dropPath: ""
    signal menuFor(string path, real x, real y)
    // путь папки под точкой (для перетаскивания)
    function pathAt(x, y) {
        const p = col.mapFromItem(sb, x, y)
        const c = col.childAt(p.x, p.y)
        return c && c.target ? c.target : ""
    }
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.sep }
    Flickable {
        ScrollBar.vertical: ThinBar {}
        anchors.fill: parent; anchors.margins: 10; anchors.topMargin: 8
        contentHeight: col.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col; width: parent.width; spacing: 1
            SideTitle { text: "Избранное" }
            Repeater {
                model: Fm.places
                SideItem {
                pill: true
                    required property var modelData
                    property string target: modelData.path
                    icon: modelData.icon; text: modelData.name
                    selected: Fm.cwd === modelData.path && !Fm.searchMode
                    border.color: sb.dropPath === target ? Theme.accent : "transparent"; border.width: 2
                    onClicked: Fm.go(modelData.path)
                    onRightClicked: (x, y) => { const p = mapToItem(sb, x, y); sb.menuFor(target, p.x, p.y) }
                }
            }
            SideTitle { text: "Места" }
            SideItem {
                pill: true
                property string target: ""
                icon: "harddisk"; iconColor: Theme.accent; text: "Этот компьютер"
                selected: Fm.cwd === Fm.computer
                onClicked: Fm.go(Fm.computer)
            }
            SideItem {
                pill: true
                property string target: Fm.trash
                icon: "trash_can_outline"; iconColor: Theme.dim; text: "Корзина"
                selected: Fm.cwd === Fm.trash
                border.color: sb.dropPath === target ? Theme.accent : "transparent"; border.width: 2
                onClicked: Fm.go(Fm.trash)
                onRightClicked: (x, y) => { const p = mapToItem(sb, x, y); sb.menuFor(target, p.x, p.y) }
            }
            SideTitle { text: "Диски"; visible: Fm.disks.length > 0 }
            Repeater {
                model: Fm.disks
                SideItem {
                    pill: true
                    required property string modelData
                    property string target: modelData
                    icon: "usb_flash_drive_outline"; iconColor: Theme.orange
                    text: modelData.substring(modelData.lastIndexOf("/") + 1)
                    selected: Fm.cwd.indexOf(modelData) === 0
                    onClicked: Fm.go(modelData)
                }
            }
        }
    }
}
