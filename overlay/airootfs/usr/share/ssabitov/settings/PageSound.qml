import QtQuick

Page {
    id: pg
    title: "Звук"
    subtitle: "Громкость, устройства вывода и микрофон"
    property int vol: 50
    property bool mute: false
    property int mic: 50
    property bool micMute: false
    property var sinks: []
    property var sources: []
    property string defSink: ""
    property string defSource: ""
    function refresh() {
        Sys.q("wpctl get-volume @DEFAULT_AUDIO_SINK@; wpctl get-volume @DEFAULT_AUDIO_SOURCE@; pactl get-default-sink; pactl get-default-source; echo ---; pactl -f json list sinks; echo; echo ---; pactl -f json list sources", out => {
            const p = s => { const m = (s || "").match(/([0-9.]+)/); return m ? Math.round(+m[1] * 100) : 0 }
            pg.vol = p(out[0]); pg.mute = (out[0] || "").indexOf("MUTED") !== -1
            pg.mic = p(out[1]); pg.micMute = (out[1] || "").indexOf("MUTED") !== -1
            pg.defSink = out[2] || ""; pg.defSource = out[3] || ""
            const a = out.indexOf("---"), b = out.lastIndexOf("---")
            try { pg.sinks = JSON.parse(out.slice(a + 1, b).join("")).map(x => ({ name: x.name, desc: x.description })) } catch (e) { pg.sinks = [] }
            try { pg.sources = JSON.parse(out.slice(b + 1).join("")).filter(x => x.name.indexOf(".monitor") === -1).map(x => ({ name: x.name, desc: x.description })) } catch (e) { pg.sources = [] }
        })
    }
    Component.onCompleted: refresh()
    Timer { id: vt; interval: 60; property real v; onTriggered: Sys.run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", Math.round(v) + "%"]) }
    Timer { id: mt; interval: 60; property real v; onTriggered: Sys.run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SOURCE@", Math.round(v) + "%"]) }

    Group {
        title: "Системные звуки"
        footer: "Звук входа, разблокировки и уведомлений. В режиме «Не беспокоить» уведомления беззвучны."
        SRow {
            first: true; icon: "bell"; iconBg: "#ff9f0a"; title: "Звуки системы"; sub: "Вход, разблокировка, уведомления"
            Toggle { on: Sys.get("sounds", true); onToggled: Sys.set("sounds", !Sys.get("sounds", true)) }
        }
        SRow { title: "Проверить звук уведомления"; Btn { text: "Воспроизвести"; onClicked: Sys.run(["ssabitov-sound", "notify"]) } }
    }
    Group {
        title: "Вывод"
        SRow {
            first: true; icon: "volume"; iconBg: "#ff375f"; title: "Громкость"; sub: pg.mute ? "Звук выключен" : pg.vol + "%"
            SSlider { tick: true; width: 240; icon: "speaker-dark"; value: pg.vol; onMoved: v => { pg.vol = Math.round(v); vt.v = v; if (!vt.running) vt.start() } }
            Toggle { on: !pg.mute; onToggled: { pg.mute = !pg.mute; Sys.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", pg.mute ? "1" : "0"]) } }
        }
        Repeater {
            model: pg.sinks
            SRow {
                required property var modelData
                title: modelData.desc; sub: modelData.name === pg.defSink ? "Используется сейчас" : ""
                clickable: true; onClicked: { pg.defSink = modelData.name; Sys.run(["pactl", "set-default-sink", modelData.name]) }
                Text { text: modelData.name === pg.defSink ? "✓" : ""; color: Theme.accent; font.pixelSize: 14 }
            }
        }
        SRow { visible: pg.sinks.length === 0; title: "Устройства вывода не найдены" }
    }
    Group {
        title: "Микрофон"
        SRow {
            first: true; icon: "mic"; iconBg: "#ff9f0a"; title: "Уровень микрофона"; sub: pg.micMute ? "Микрофон выключен" : pg.mic + "%"
            SSlider { width: 240; value: pg.mic; onMoved: v => { pg.mic = Math.round(v); mt.v = v; if (!mt.running) mt.start() } }
            Toggle { on: !pg.micMute; onToggled: { pg.micMute = !pg.micMute; Sys.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", pg.micMute ? "1" : "0"]) } }
        }
        Repeater {
            model: pg.sources
            SRow {
                required property var modelData
                title: modelData.desc
                clickable: true; onClicked: { pg.defSource = modelData.name; Sys.run(["pactl", "set-default-source", modelData.name]) }
                Text { text: modelData.name === pg.defSource ? "✓" : ""; color: Theme.accent; font.pixelSize: 14 }
            }
        }
        SRow { visible: pg.sources.length === 0; title: "Микрофоны не найдены" }
    }
    Group {
        footer: "Bluetooth-наушники появляются в списке «Вывод» сразу после подключения."
        SRow { first: true; title: "Обновить устройства"; Btn { text: "Обновить"; onClicked: pg.refresh() } }
    }
}
