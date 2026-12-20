// =====================================================================
//  Первый экран live-флешки: «Установить на диск» или «Попробовать (Live)».
//  • Пункт меню загрузки «Install to disk» (ssabitov.mode=install) —
//    установщик открывается сразу, без этого экрана.
//  • Пункт «Live» — показывается этот экран (один раз за загрузку).
//  На установленной системе экран не появляется никогда.
// =====================================================================
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

PanelWindow {
    id: wl
    property bool shown: false
    property real t: shown ? 1 : 0
    Behavior on t { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    screen: Quickshell.screens[0]
    visible: t > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ssabitov-welcome"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    readonly property string nf: "Symbols Nerd Font"
    function glyph(cp) { return String.fromCodePoint(cp) }

    // какой пункт выбрали в меню флешки
    Process {
        id: probe
        running: true
        command: ["sh", "-c", '[ -d /run/archiso ] || exit 0; f="${XDG_RUNTIME_DIR:-/tmp}/ssabitov-welcome"; [ -e "$f" ] && exit 0; : > "$f"; m=$(grep -o "ssabitov.mode=[a-z]*" /proc/cmdline | head -n1 | cut -d= -f2); echo "MODE ${m:-ask}"']
        stdout: SplitParser {
            onRead: l => {
                if (l === "MODE install") startInstall.start()
                else if (l === "MODE ask") wl.shown = true
            }
        }
    }
    Timer { id: startInstall; interval: 1200; onTriggered: Quickshell.execDetached(["ssabitov-installer"]) }

    function install() { shown = false; Quickshell.execDetached(["ssabitov-installer"]) }
    function live() { shown = false }

    Item {
        anchors.fill: parent
        opacity: wl.t
        focus: wl.shown
        Keys.onEscapePressed: wl.live()
        Keys.onReturnPressed: wl.install()

        Rectangle { anchors.fill: parent; color: "#e6070709" }
        // мягкое красное свечение снизу
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1; strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: wl.width / 2; centerY: wl.height * 1.08; centerRadius: wl.width * 0.62
                    focalX: centerX; focalY: centerY
                    GradientStop { position: 0; color: "#6a0d17" }
                    GradientStop { position: 0.55; color: "#260509" }
                    GradientStop { position: 1; color: "#00000000" }
                }
                startX: 0; startY: 0
                PathLine { x: wl.width; y: 0 }
                PathLine { x: wl.width; y: wl.height }
                PathLine { x: 0; y: wl.height }
                PathLine { x: 0; y: 0 }
            }
        }
        // красный луч, как на значке Store
        Rectangle {
            width: parent.width * 1.6; height: 2; rotation: -12
            x: -parent.width * 0.3; y: parent.height * 0.7
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: "#ff3a46" }
                GradientStop { position: 1; color: "transparent" } }
            opacity: 0.7
        }

        Column {
            anchors.centerIn: parent
            spacing: 18
            scale: 0.94 + 0.06 * wl.t

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "file:///usr/share/ssabitov/logo-app.svg"
                width: 84; height: 84; sourceSize: Qt.size(168, 168); smooth: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "ДОБРО ПОЖАЛОВАТЬ В SSABITOV OS"
                color: "white"; font.family: "Unbounded"; font.pixelSize: Math.min(30, wl.width / 34); font.weight: Font.Black
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Вы запустили систему с флешки. Что делаем?"
                color: "#b3b3bd"; font.family: "Manrope"; font.pixelSize: 16; font.weight: Font.Medium
            }
            Item { width: 1; height: 8 }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22
                Repeater {
                    model: [
                        { k: "install", g: 983754, t: "Установить на диск", d: "Ssabitov станет основной системой компьютера: запуск без флешки, быстрее, программы и файлы сохраняются.", hint: "Enter" },
                        { k: "live", g: 987807, t: "Попробовать (Live)", d: "Работать прямо с флешки, ничего не меняя на компьютере. После перезагрузки всё сбросится.", hint: "Esc" }
                    ]
                    Rectangle {
                        id: card
                        required property var modelData
                        readonly property bool main: modelData.k === "install"
                        width: Math.min(340, (wl.width - 120) / 2); height: 250; radius: 28
                        color: ma.containsMouse ? (main ? "#2a0b10" : "#18181d") : (main ? "#1c0a0d" : "#111115")
                        border.color: main ? (ma.containsMouse ? "#ff2d3a" : "#6a1a22") : (ma.containsMouse ? "#4a4a55" : "#25252c")
                        border.width: main ? 1.5 : 1
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        scale: ma.pressed ? 0.97 : ma.containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                        Rectangle {
                            width: 58; height: 58; radius: 18; x: 26; y: 26
                            color: card.main ? "#d10f1d" : "#1f1f26"
                            gradient: card.main ? redG : null
                            Gradient { id: redG; GradientStop { position: 0; color: "#ff2d3a" } GradientStop { position: 1; color: "#c10d1a" } }
                            Text { anchors.centerIn: parent; text: wl.glyph(card.modelData.g); font.family: wl.nf; font.pixelSize: 30; color: "white" }
                        }
                        Rectangle {
                            anchors.right: parent.right; anchors.rightMargin: 22; y: 30
                            width: kh.width + 16; height: 24; radius: 12; color: "#14ffffff"
                            Text { id: kh; anchors.centerIn: parent; text: card.modelData.hint; color: "#9a9aa5"; font.family: "Manrope"; font.pixelSize: 11; font.weight: Font.Bold }
                        }
                        Column {
                            x: 26; y: 104; width: parent.width - 52; spacing: 10
                            Text { text: card.modelData.t; color: "white"; font.family: "Manrope"; font.pixelSize: 20; font.weight: Font.ExtraBold }
                            Text { width: parent.width; wrapMode: Text.WordWrap; text: card.modelData.d; color: "#a8a8b3"; font.family: "Manrope"; font.pixelSize: 13; lineHeight: 1.15 }
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
                            text: wl.glyph(983124); font.family: wl.nf; font.pixelSize: 22
                            color: card.main ? "#ff2d3a" : "#6b6b75"
                            x: ma.containsMouse ? 4 : 0
                        }
                        MouseArea {
                            id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: card.main ? wl.install() : wl.live()
                        }
                    }
                }
            }
            Item { width: 1; height: 4 }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Установщик можно открыть и позже: Launchpad → «Установка». Пароль live-системы: 20110208"
                color: "#6b6b75"; font.family: "Manrope"; font.pixelSize: 12
            }
        }
    }
}
