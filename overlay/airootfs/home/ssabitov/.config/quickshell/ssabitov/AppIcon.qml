// Иконка приложения: своя из /usr/share/ssabitov/apps → тема → цветная плитка с буквой
import Quickshell
import QtQuick

Item {
    id: ai
    property string icon: ""
    property string label: "?"
    property bool logo: false
    property int size: 48
    property bool dimmed: false
    width: size; height: size
    property int stage: 0          // 0 — своя иконка, 1 — тема, 2 — плитка
    onIconChanged: stage = 0
    readonly property string src: {
        if (logo || icon === "ssabitov-logo") return "file:///usr/share/ssabitov/logo-app.svg"
        if (icon === "" || icon === "-") return ""
        if (icon.startsWith("/")) return "file://" + icon
        if (stage === 0) return "file:///usr/share/ssabitov/apps/" + icon + ".svg"
        if (stage === 1) return Quickshell.iconPath(icon, true)
        return ""
    }
    readonly property int hue: {
        let h = 11
        for (let i = 0; i < label.length; i++) h = (h * 31 + label.charCodeAt(i)) % 360
        return h
    }
    opacity: dimmed ? 0.45 : 1
    Image {
        id: img
        anchors.fill: parent
        source: ai.src
        sourceSize: Qt.size(ai.size * 2, ai.size * 2)
        asynchronous: true
        smooth: true; mipmap: true
        visible: status === Image.Ready
        onStatusChanged: if (status === Image.Error && ai.stage < 2) ai.stage++
    }
    Rectangle {
        anchors.fill: parent; anchors.margins: ai.size * 0.07
        visible: !img.visible && (ai.src === "" || img.status === Image.Error)
        radius: width * 0.235
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.hsla(ai.hue / 360, 0.72, 0.62, 1) }
            GradientStop { position: 1; color: Qt.hsla(ai.hue / 360, 0.78, 0.42, 1) }
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: parent.height / 2; radius: parent.radius; color: "#22ffffff"
        }
        Text {
            anchors.centerIn: parent
            text: ai.label.charAt(0).toUpperCase()
            color: "white"; font.family: Theme.font; font.pixelSize: ai.size * 0.42; font.weight: Font.Bold
        }
    }
}
