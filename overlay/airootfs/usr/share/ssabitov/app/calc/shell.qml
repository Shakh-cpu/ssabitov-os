// =====================================================================
//  Ssabitov — «Калькулятор»: обычный и инженерный, история, клавиатура
// =====================================================================
import Quickshell
import QtQuick

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Калькулятор"
        w0: 780; h0: 600
        minimumSize: Qt.size(360, 440)
        color: Theme.light ? "#f2f2f5" : "#18191e"

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property bool sci: true
            readonly property bool sciShown: sci && (width - (hist ? histW : 0)) >= 560
            property bool hist: false
            property string expr: ""
            property string result: "0"
            property bool justDone: false
            property bool error: false
            property var history: []
            property real memory: 0
            readonly property real histW: Math.max(240, Math.min(320, width * 0.28))
            property bool memToast: false
            Component.onCompleted: App.load("history.json", { list: [], sci: true, deg: true }, h => { root.history = h.list || []; root.sci = !!h.sci; Calc.deg = h.deg !== false })
            function save() { App.save("history.json", { list: history.slice(0, 100), sci: sci, deg: Calc.deg }) }
            onSciChanged: save()

            readonly property string preview: {
                if (expr === "" || justDone) return ""
                try { const v = Calc.evaluate(closeParens(expr)); return Calc.fmt(v) } catch (e) { return "" }
            }
            function closeParens(s) { const o = (s.match(/\(/g) || []).length - (s.match(/\)/g) || []).length; return s + ")".repeat(Math.max(0, o)) }
            function lastNumber() { const m = expr.match(/[0-9,]+$/); return m ? m[0] : "" }
            function input(k) {
                error = false
                const ops = ["+", "−", "×", "÷", "^"]
                if (justDone) { justDone = false; if (ops.indexOf(k) !== -1 || k === "%" || k === "!") expr = result.replace(/ /g, ""); else expr = "" }
                if (k === "AC") { expr = ""; result = "0"; return }
                if (k === "⌫") { const m = expr.match(/(sin\(|cos\(|tan\(|asin\(|acos\(|atan\(|ln\(|log\(|√\()$/); expr = m ? expr.slice(0, -m[1].length) : expr.slice(0, -1); return }
                if (k === "=") { equals(); return }
                if (k === "±") {
                    const n = lastNumber()
                    if (n === "") { expr = expr === "" ? "−" : expr; return }
                    const before = expr.slice(0, -n.length)
                    if (before.endsWith("(−")) expr = before.slice(0, -2) + n
                    else expr = before + "(−" + n
                    return
                }
                if (ops.indexOf(k) !== -1) {
                    if (expr === "" && k !== "−") expr = "0"
                    if (ops.indexOf(expr.slice(-1)) !== -1) expr = expr.slice(0, -1)
                    expr += k; return
                }
                if (k === ",") { const n = lastNumber(); if (n.indexOf(",") !== -1) return; if (n === "") expr += "0"; expr += ","; return }
                if (["sin", "cos", "tan", "asin", "acos", "atan", "ln", "log", "√"].indexOf(k) !== -1) { expr += k + "("; return }
                if (k === "x²") { expr += "^2"; return }
                if (k === "x³") { expr += "^3"; return }
                if (k === "Rand") { expr += Calc.fmt(Math.random()).replace(/ /g, ""); return }
                if (k === "mc") { memory = 0; return }
                if (k === "mr") { expr += Calc.fmt(memory).replace(/ /g, "").replace("−", "(−") + (memory < 0 ? ")" : ""); return }
                if (k === "m+" || k === "m−") { try { const v = Calc.evaluate(closeParens(expr || "0")); memory += k === "m+" ? v : -v; toast.show("") } catch (e) {} return }
                if (k === "1/x") { expr = "1÷(" + (expr || "0") + ")"; return }
                if (k === "10ˣ") { expr += "10^"; return }
                if (k === "eˣ") { expr += "e^"; return }
                if (k === "0" && expr === "0") return
                expr += k
            }
            function equals() {
                if (expr === "") return
                try {
                    const e = closeParens(expr)
                    const v = Calc.evaluate(e)
                    result = Calc.fmt(v)
                    history = [{ e: e, r: result }].concat(history).slice(0, 100); save()
                    expr = e; justDone = true
                    bump.restart()
                } catch (err) { error = true; result = err === "div0" ? "На ноль делить нельзя" : "Ошибка"; justDone = true; shake.restart() }
            }

            // ---------- экран ----------
            Item {
                id: screen
                width: root.width - (root.hist ? root.histW : 0); height: Math.max(120, Math.min(230, root.height * 0.27))
                Row {
                    x: 10; y: 8; spacing: 2
                    IconBtn { icon: "calculator"; active: root.sci; onClicked: root.sci = !root.sci }
                    IconBtn { icon: "clock_outline"; active: root.hist; onClicked: root.hist = !root.hist }
                    Rectangle {
                        visible: root.sciShown; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 22; radius: 6; color: Theme.card
                        Text { anchors.centerIn: parent; text: Calc.deg ? "Град" : "Рад"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; onClicked: { Calc.deg = !Calc.deg; root.save() } }
                    }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 20; y: 46; width: parent.width - 40
                    horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft
                    text: root.expr.replace(/([+−×÷^])/g, " $1 ") || " "
                    color: Theme.dim; font.family: Theme.font; font.pixelSize: Math.max(16, Math.min(26, screen.height * 0.13))
                }
                Text {
                    id: big
                    anchors.right: parent.right; anchors.rightMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                    width: parent.width - 36; horizontalAlignment: Text.AlignRight
                    text: root.justDone || root.preview === "" ? (root.justDone ? root.result : (root.expr === "" ? "0" : root.expr.replace(/([+−×÷^])/g, " $1 "))) : root.preview
                    color: root.error ? Theme.red : (root.justDone || root.preview === "" ? Theme.fg : Theme.faint)
                    font.family: Theme.font; font.weight: Font.Light
                    readonly property real basePx: Math.max(40, Math.min(92, screen.height * 0.45))
                    font.pixelSize: Math.max(22, Math.min(basePx, basePx * 11 / Math.max(11, text.length)))
                    fontSizeMode: Text.HorizontalFit; minimumPixelSize: 18; elide: Text.ElideLeft
                    Behavior on font.pixelSize { NumberAnimation { duration: Theme.fast } }
                    SequentialAnimation on scale { id: bump; running: false; NumberAnimation { to: 1.06; duration: 90 } NumberAnimation { to: 1; duration: Theme.spring; easing.type: Easing.OutBack } }
                    SequentialAnimation { id: shake; running: false
                        NumberAnimation { target: big; property: "anchors.rightMargin"; to: 28; duration: 50 }
                        NumberAnimation { target: big; property: "anchors.rightMargin"; to: 10; duration: 70 }
                        NumberAnimation { target: big; property: "anchors.rightMargin"; to: 18; duration: 60 } }
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: m => { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [{ text: "Скопировать", icon: "content_copy", key: "Ctrl+C", action: () => root.copy() }]) } }
                }
            }
            function copy() { App.run(["wl-copy", "--", (justDone ? result : (preview || "0")).replace(/ /g, "").replace("−", "-")]); toast.show("Скопировано") }

            // ---------- кнопки ----------
            Grid {
                id: pad
                anchors.top: screen.bottom; anchors.topMargin: 4; x: 12
                readonly property int cols: root.sciShown ? 9 : 4
                readonly property real gap: Math.max(6, Math.min(12, root.width / 90))
                readonly property real cw: Math.floor((screen.width - 24 - (cols - 1) * gap) / cols)
                readonly property real ch: Math.floor((root.height - screen.height - 4 - 12 - 4 * gap) / 5)
                columns: cols; spacing: gap
                readonly property var basic: ["AC", "±", "%", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "⌫", "0", ",", "="]
                readonly property var sciKeys: ["(", ")", "x²", "x³", "^", "sin", "cos", "tan", "π", "e", "asin", "acos", "atan", "√", "1/x", "ln", "log", "10ˣ", "eˣ", "!", "mc", "m+", "m−", "mr", "Rand"]
                readonly property var keys: {
                    if (!root.sciShown) return basic
                    const out = []
                    for (let r = 0; r < 5; r++) out.push(...sciKeys.slice(r * 5, r * 5 + 5), ...basic.slice(r * 4, r * 4 + 4))
                    return out
                }
                Repeater {
                    model: pad.keys
                    Rectangle {
                        id: key
                        required property string modelData
                        readonly property bool op: ["÷", "×", "−", "+", "="].indexOf(modelData) !== -1
                        readonly property bool fn: ["AC", "±", "%", "⌫"].indexOf(modelData) !== -1
                        readonly property bool sciK: pad.sciKeys.indexOf(modelData) !== -1 && pad.basic.indexOf(modelData) === -1
                        width: pad.cw; height: pad.ch; radius: Math.min(width, height) * 0.2
                        color: op ? Theme.orange : fn ? (Theme.light ? "#d4d4d9" : "#5a5b63") : sciK ? (Theme.light ? "#e4e4e9" : "#2c2d34") : (Theme.light ? "#ffffff" : "#3a3b43")
                        border.color: Theme.light ? "#14000000" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: key.modelData === "AC" && root.expr !== "" && !root.justDone ? "C" : key.modelData
                            color: key.op ? "white" : Theme.fg
                            font.family: Theme.font; font.pixelSize: Math.max(13, Math.min(key.sciK ? 24 : 38, key.height * (key.sciK ? 0.3 : 0.36))); font.weight: key.sciK ? Font.Normal : Font.Medium
                        }
                        Rectangle { anchors.fill: parent; radius: parent.radius; color: "white"; opacity: km.pressed ? 0.25 : (km.containsMouse ? 0.08 : 0); Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
                        scale: km.pressed ? 0.93 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onClicked: { if (key.modelData === "AC" && root.expr !== "" && !root.justDone) root.input("⌫"); else root.input(key.modelData) } }
                    }
                }
            }

            // ---------- история ----------
            Rectangle {
                visible: root.hist
                anchors.right: parent.right; width: root.histW; height: parent.height
                color: Theme.light ? "#e9e9ee" : "#1f2026"
                Rectangle { width: 1; height: parent.height; color: Theme.sep }
                Text { x: 16; y: 14; text: "История"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { anchors.right: parent.right; anchors.rightMargin: 14; y: 16; text: "Очистить"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12; visible: root.history.length > 0
                    MouseArea { anchors.fill: parent; onClicked: { root.history = []; root.save() } } }
                ListView {
                    anchors.fill: parent; anchors.topMargin: 46; clip: true; spacing: 2
                    model: root.history
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width; height: 54; color: hm.containsMouse ? Theme.hover : "transparent"
                        Column { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            Text { anchors.right: parent.right; text: modelData.e.replace(/([+−×÷^])/g, " $1 "); color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; width: Math.min(implicitWidth, root.histW - 34); elide: Text.ElideLeft; horizontalAlignment: Text.AlignRight }
                            Text { anchors.right: parent.right; text: "= " + modelData.r; color: Theme.fg; font.family: Theme.font; font.pixelSize: 17 } }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.expr = modelData.r.replace(/ /g, ""); root.justDone = false } }
                    }
                }
                Text { anchors.centerIn: parent; visible: root.history.length === 0; text: "Пока пусто"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 13 }
            }

            Keys.onPressed: e => {
                const t = e.text, ctrl = e.modifiers & Qt.ControlModifier
                if (ctrl && e.key === Qt.Key_C) { copy(); e.accepted = true; return }
                if (ctrl && e.key === Qt.Key_V) { App.query(["wl-paste", "-n"], o => { const s = (o[0] || "").replace(/\s/g, "").replace(/\./g, ",").replace(/\*/g, "×").replace(/\//g, "÷").replace(/-/g, "−"); if (/^[0-9,+−×÷^()%]+$/.test(s)) { root.justDone = false; root.expr += s } }); e.accepted = true; return }
                const map = { "*": "×", "/": "÷", "-": "−", "+": "+", ".": ",", ",": ",", "^": "^", "%": "%", "(": "(", ")": ")", "!": "!" }
                if (/^[0-9]$/.test(t)) input(t)
                else if (map[t]) input(map[t])
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || t === "=") input("=")
                else if (e.key === Qt.Key_Backspace) input("⌫")
                else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Delete) input("AC")
                else return
                e.accepted = true
            }
            PopMenu { id: menu }
            Rectangle {
                id: toast
                property bool on: false
                anchors.horizontalCenter: screen.horizontalCenter; y: on ? 40 : 20
                width: tl.width + 28; height: 28; radius: 14; color: Theme.light ? "#ee1d1d1f" : "#eef2f2f7"; opacity: on ? 1 : 0; z: 99
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                Text { id: tl; anchors.centerIn: parent; text: root.memToast ? "Память: " + Calc.fmt(root.memory) : "Скопировано"; color: Theme.light ? "white" : "#1d1d1f"; font.family: Theme.font; font.pixelSize: 12 }
                function show(t) { root.memToast = t === ""; on = true; tt.restart() }
                Timer { id: tt; interval: 1300; onTriggered: toast.on = false }
            }
        }
    }
}
