// Кнопка Store: закруглённая «таблетка», красный градиент, свечение, нажатие с пружинкой
import QtQuick

Item {
    id: b
    property string text: ""
    property string icon: ""             // имя значка из Ic
    property string kind: "primary"      // primary | ghost | danger | done
    property bool disabled: false
    property real progress: -1           // 0…100 — кнопка превращается в полосу загрузки
    property int h: 36
    signal clicked()
    implicitWidth: row.implicitWidth + (text === "" ? 0 : 32) + (text === "" ? h : 0)
    implicitHeight: h
    width: implicitWidth; height: implicitHeight
    opacity: disabled ? 0.45 : 1
    scale: ma.pressed ? 0.95 : ma.containsMouse && !disabled ? 1.03 : 1
    Behavior on scale { NumberAnimation { duration: Sk.fast; easing.type: Easing.OutBack } }

    // свечение под красной кнопкой
    Rectangle {
        visible: b.kind === "primary" && !b.disabled
        anchors.fill: bgr; anchors.margins: -3; radius: height / 2
        color: "transparent"; border.width: 3
        border.color: Qt.rgba(1, 0.18, 0.23, ma.containsMouse ? 0.35 : 0.14)
        Behavior on border.color { ColorAnimation { duration: Sk.fast } }
    }
    Rectangle {
        id: bgr
        anchors.fill: parent; radius: height / 2
        clip: true
        color: b.kind === "ghost" ? (ma.containsMouse ? "#23232b" : "#17171c")
             : b.kind === "danger" ? (ma.containsMouse ? "#3a1116" : "#24100f")
             : b.kind === "done" ? (ma.containsMouse ? "#1f2a24" : "#16201a") : Sk.red2
        border.color: b.kind === "ghost" ? Sk.line : b.kind === "danger" ? "#5a1820" : b.kind === "done" ? "#24543a" : "transparent"
        Behavior on color { ColorAnimation { duration: Sk.fast } }
        gradient: b.kind === "primary" ? grad : null
        Gradient {
            id: grad
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: ma.containsMouse ? "#ff4553" : Sk.red }
            GradientStop { position: 1; color: ma.containsMouse ? "#e31726" : Sk.red2 }
        }
        // блик
        Rectangle { visible: b.kind === "primary"; width: parent.width; height: parent.height / 2; color: "#16ffffff"; radius: parent.radius }
        // режим загрузки: заполнение слева направо + бегущий отблеск
        Rectangle {
            visible: b.progress >= 0
            width: parent.width * Math.max(0.04, b.progress / 100); height: parent.height
            color: "#33ffffff"
            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: b.progress >= 0
            width: parent.height * 1.6; height: parent.height * 3; rotation: 20; y: -parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00ffffff" }
                GradientStop { position: 0.5; color: "#38ffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
            NumberAnimation on x { running: b.progress >= 0 && b.visible; from: -60; to: b.width + 60; duration: 1200; loops: Animation.Infinite }
        }
    }
    Row {
        id: row
        anchors.centerIn: parent; spacing: 7
        Text {
            visible: b.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: Ic.c(b.icon); font.family: Ic.family; font.pixelSize: b.h * 0.48
            color: b.kind === "danger" ? "#ff6b75" : b.kind === "done" ? Sk.ok : "white"
        }
        Text {
            visible: b.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: b.text
            color: b.kind === "danger" ? "#ff6b75" : b.kind === "done" ? Sk.ok : "white"
            font.family: Sk.body; font.pixelSize: b.h * 0.37; font.weight: Font.Bold
        }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true
        cursorShape: b.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
        enabled: !b.disabled
        onClicked: b.clicked()
    }
}
