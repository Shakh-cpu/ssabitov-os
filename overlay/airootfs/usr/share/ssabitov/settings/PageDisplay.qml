import QtQuick

Page {
    id: pg
    title: "Экран"
    subtitle: "Разрешение, масштаб, поворот, яркость и ночной режим"
    property var outs: []
    property bool backlight: false
    property int bright: 100
    readonly property var scales: [1, 1.25, 1.5, 1.75, 2]
    readonly property var turns: ["normal", "90", "180", "270"]
    function refresh() {
        Sys.query(["swaymsg", "-t", "get_outputs", "-r"], out => {
            try {
                pg.outs = JSON.parse(out.join("")).map(o => ({
                    name: o.name, label: (o.make + " " + o.model).trim(), active: o.active,
                    mode: o.current_mode ? o.current_mode.width + "x" + o.current_mode.height + "@" + (o.current_mode.refresh / 1000).toFixed(0) + "Hz" : "",
                    modes: (o.modes || []).map(m => m.width + "x" + m.height + "@" + (m.refresh / 1000).toFixed(0) + "Hz").filter((v, i, a) => a.indexOf(v) === i),
                    scale: o.scale || 1, transform: o.transform || "normal"
                }))
            } catch (e) { pg.outs = [] }
        })
        Sys.q("brightnessctl -l -c backlight -m 2>/dev/null | head -n1", out => { const f = (out[0] || "").split(","); pg.backlight = f.length >= 4; if (pg.backlight) pg.bright = parseInt(f[3]) })
    }
    function apply(o, mode, scale, tr) {
        Sys.sway("display-" + o.name, ["output " + o.name + " mode " + mode + " scale " + scale + " transform " + tr])
        Qt.callLater(refresh)
    }
    Component.onCompleted: refresh()
    Timer { id: bt; interval: 60; property real v; onTriggered: Sys.run(["brightnessctl", "-q", "set", Math.max(3, Math.round(v)) + "%"]) }

    Repeater {
        model: pg.outs
        Group {
            id: g
            required property var modelData
            title: "Монитор " + modelData.name + (modelData.label !== "" ? " · " + modelData.label : "")
            SRow {
                first: true; icon: "monitor"; iconBg: "#5e5ce6"; title: "Разрешение и частота"
                sub: "Сейчас: " + g.modelData.mode
                Pick {
                    width: 200
                    model: g.modelData.modes.length ? g.modelData.modes : [g.modelData.mode]
                    current: Math.max(0, model.indexOf(g.modelData.mode))
                    onPicked: i => pg.apply(g.modelData, model[i], g.modelData.scale, g.modelData.transform)
                }
            }
            SRow {
                title: "Масштаб"; sub: "Крупнее текст и значки на экранах с высокой плотностью"
                Seg {
                    model: ["100%", "125%", "150%", "175%", "200%"]
                    current: Math.max(0, pg.scales.indexOf(g.modelData.scale))
                    onPicked: i => pg.apply(g.modelData, g.modelData.mode, pg.scales[i], g.modelData.transform)
                }
            }
            SRow {
                title: "Поворот"
                Seg {
                    model: ["Обычный", "90°", "180°", "270°"]
                    current: Math.max(0, pg.turns.indexOf(g.modelData.transform))
                    onPicked: i => pg.apply(g.modelData, g.modelData.mode, g.modelData.scale, pg.turns[i])
                }
            }
        }
    }
    Group {
        visible: pg.outs.length === 0
        SRow { first: true; title: "Не удалось получить список мониторов"; sub: "Эти настройки работают внутри рабочего стола Ssabitov" }
    }
    Group {
        title: "Яркость"
        visible: pg.backlight
        SRow {
            first: true; icon: "sun-white"; iconBg: "#ff9f0a"; title: "Яркость экрана"; sub: pg.bright + "%"
            SSlider { width: 280; icon: "sun"; value: pg.bright; onMoved: v => { pg.bright = Math.round(v); bt.v = v; if (!bt.running) bt.start() } }
        }
    }
    Group {
        title: "Ночной режим"
        footer: "Делает цвета теплее и снижает синий свет — глазам легче вечером. В режиме «Авто» включается на закате и выключается на рассвете (по Алматы)."
        SRow {
            first: true; icon: "moon"; iconBg: "#ff9f0a"; title: "Ночной режим"
            Toggle { on: Sys.get("nightLight", false); onToggled: Sys.set("nightLight", !Sys.get("nightLight", false)) }
        }
        SRow {
            title: "Когда включать"
            Seg { model: ["Авто (закат)", "Всегда"]; current: Sys.get("nightMode", "auto") === "always" ? 1 : 0; onPicked: i => Sys.set("nightMode", i === 1 ? "always" : "auto") }
        }
        SRow {
            title: "Теплота цвета"; sub: Sys.get("nightTemp", 4200) + " K"
            SSlider { width: 260; value: (6000 - Sys.get("nightTemp", 4200)) / 30; onReleased: v => Sys.set("nightTemp", Math.round((6000 - v * 30) / 100) * 100) }
        }
    }
}
