import QtQuick

Page {
    id: pg
    title: "Аккумулятор и питание"
    subtitle: "Заряд, режим питания, сон и автоблокировка"
    property int cap: -1
    property string status: ""
    property string health: ""
    property string cycles: ""
    property bool ppd: false
    property string profile: ""
    readonly property var mins: [1, 2, 5, 10, 15, 30, 60, 0]
    readonly property var minNames: ["1 минута", "2 минуты", "5 минут", "10 минут", "15 минут", "30 минут", "1 час", "Никогда"]
    readonly property var profiles: ["power-saver", "balanced", "performance"]
    Component.onCompleted: {
        Sys.q('b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); if [ -n "$b" ]; then cat $b/capacity $b/status; f=$(cat $b/energy_full 2>/dev/null || cat $b/charge_full 2>/dev/null); d=$(cat $b/energy_full_design 2>/dev/null || cat $b/charge_full_design 2>/dev/null); [ -n "$f" ] && [ -n "$d" ] && echo $((f*100/d)) || echo -; cat $b/cycle_count 2>/dev/null || echo -; fi', out => {
            if (out.length >= 2) { pg.cap = +out[0]; pg.status = out[1]; pg.health = out[2] || "-"; pg.cycles = out[3] || "-" }
        })
        Sys.q("command -v powerprofilesctl >/dev/null && powerprofilesctl get", out => { pg.ppd = out.length > 0; pg.profile = out[0] || "" })
    }
    function st(s) { return { Charging: "Заряжается", Discharging: "От батареи", Full: "Полностью заряжена", "Not charging": "Не заряжается" }[s] || s }

    Group {
        visible: pg.cap >= 0
        title: "Аккумулятор"
        Item {
            width: parent.width; height: 90
            Rectangle {
                x: 18; anchors.verticalCenter: parent.verticalCenter
                width: 130; height: 54; radius: 12; color: "transparent"; border.color: Theme.fg; border.width: 2.5; opacity: 0.85
                Rectangle {
                    x: 5; y: 5; height: parent.height - 10; radius: 7
                    width: (parent.width - 10) * pg.cap / 100
                    color: pg.status === "Charging" ? Theme.green : (pg.cap <= 20 ? Theme.red : Theme.fg)
                    Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                }
                Rectangle { x: parent.width + 2; y: 18; width: 5; height: 18; radius: 2; color: Theme.fg }
            }
            Column {
                x: 172; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Text { text: pg.cap + "%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                Text { text: pg.st(pg.status); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
            }
        }
        SRow { title: "Состояние батареи"; sub: "Ёмкость относительно новой"; Text { text: pg.health === "-" ? "—" : pg.health + "%"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 } }
        SRow { title: "Циклы зарядки"; Text { text: pg.cycles === "-" ? "—" : pg.cycles; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 } }
    }
    Group {
        visible: pg.ppd
        title: "Режим питания"
        SRow {
            first: true; icon: "battery"; iconBg: "#30d158"; title: "Режим"; sub: "«Производительность» — для игр, «Экономия» — дольше работа от батареи"
            Seg { model: ["Экономия", "Баланс", "Производительность"]; current: Math.max(0, pg.profiles.indexOf(pg.profile)); onPicked: i => { pg.profile = pg.profiles[i]; Sys.run(["powerprofilesctl", "set", pg.profiles[i]]) } }
        }
    }
    Group {
        title: "Сон и блокировка"
        SRow {
            first: true; icon: "lock"; iconBg: "#8e8e93"; title: "Блокировать экран через"
            Pick { width: 160; model: pg.minNames; current: Math.max(0, pg.mins.indexOf(Sys.get("lockMin", 5))); onPicked: i => Sys.set("lockMin", pg.mins[i]) }
        }
        SRow {
            icon: "monitor"; iconBg: "#5e5ce6"; title: "Выключать экран через"
            Pick { width: 160; model: pg.minNames; current: Math.max(0, pg.mins.indexOf(Sys.get("offMin", 7))); onPicked: i => Sys.set("offMin", pg.mins[i]) }
        }
        SRow { title: "Блокировать при закрытии крышки"; Toggle { on: Sys.get("lockOnLid", true); onToggled: Sys.set("lockOnLid", !Sys.get("lockOnLid", true)) } }
    }
    Row {
        spacing: 8
        Btn { text: "Сон"; onClicked: Sys.run(["systemctl", "suspend"]) }
        Btn { text: "Перезагрузить"; onClicked: Sys.run(["systemctl", "reboot"]) }
        Btn { text: "Выключить"; danger: true; onClicked: Sys.run(["systemctl", "poweroff"]) }
    }
}
