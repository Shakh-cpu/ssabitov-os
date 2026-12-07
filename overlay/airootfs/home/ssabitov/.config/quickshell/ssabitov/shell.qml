// Ssabitov Shell — верхняя панель + нижний док (Quickshell / QML)
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    // ---- палитра ----
    readonly property color bg:     "#cc0a0c16"
    readonly property color fg:     "#d6def5"
    readonly property color dim:    "#7c86a8"
    readonly property color accent: "#78a0ff"

    // ---- системные данные ----
    property string cpu: "0"
    property string ram: "0"
    property string temp: "0"

    Process {
        id: stats
        command: ["/usr/local/bin/ssabitov-stats"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const p = data.split("|")
                if (p.length >= 3) { root.cpu = p[0]; root.ram = p[1]; root.temp = p[2] }
            }
        }
    }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: stats.running = true }

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // ============ ВЕРХНЯЯ ПАНЕЛЬ ============
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            implicitHeight: 34
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 12
                color: root.bg

                // слева: имя + рабочие столы
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Text { text: "Ssabitov"; color: root.accent; font.bold: true; font.pixelSize: 14 }

                    Row {
                        spacing: 6
                        Repeater {
                            model: 5
                            Rectangle {
                                readonly property bool active:
                                    Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === index + 1
                                width: active ? 22 : 10
                                height: 10
                                radius: 5
                                color: active ? root.accent : "#2a2f4a"
                                Behavior on width { NumberAnimation { duration: 160 } }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Hyprland.dispatch("workspace " + (index + 1))
                                }
                            }
                        }
                    }
                }

                // по центру: время
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDateTime(clock.date, "dd MMM  HH:mm:ss")
                    color: root.fg
                    font.pixelSize: 13
                }

                // справа: монитор системы
                RowLayout {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    Text { text: "CPU " + root.cpu + "%";  color: root.fg;  font.pixelSize: 12 }
                    Text { text: "RAM " + root.ram + "%";  color: root.fg;  font.pixelSize: 12 }
                    Text { text: root.temp + "°C";         color: root.dim; font.pixelSize: 12 }
                }
            }
        }
    }

    // ============ НИЖНИЙ ДОК ============
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { bottom: true }
            implicitWidth: dock.width + 20
            implicitHeight: 70
            color: "transparent"
            exclusiveZone: 0

            property var apps: [
                { name: "Терминал", icon: "kitty",          cmd: ["kitty"] },
                { name: "Браузер",  icon: "firefox",        cmd: ["firefox"] },
                { name: "Файлы",    icon: "thunar",         cmd: ["thunar"] },
                { name: "Меню",     icon: "view-app-grid",  cmd: ["wofi", "--show", "drun"] }
            ]

            Rectangle {
                id: dock
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                height: 56
                width: row.width + 24
                radius: 18
                color: root.bg
                border.color: "#2a2f4a"
                border.width: 1

                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 10

                    Repeater {
                        model: apps
                        Rectangle {
                            required property var modelData
                            width: 42; height: 42; radius: 12
                            color: hover.containsMouse ? "#1c2140" : "transparent"
                            scale: hover.containsMouse ? 1.18 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }

                            Image {
                                id: ico
                                anchors.centerIn: parent
                                width: 28; height: 28
                                source: Quickshell.iconPath(modelData.icon, true)
                                visible: status === Image.Ready
                            }
                            // запасной вариант, если иконки нет
                            Text {
                                anchors.centerIn: parent
                                visible: !ico.visible
                                text: modelData.name.charAt(0)
                                color: root.accent
                                font.pixelSize: 18
                                font.bold: true
                            }
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Quickshell.execDetached(modelData.cmd)
                            }
                        }
                    }
                }
            }
        }
    }
}
