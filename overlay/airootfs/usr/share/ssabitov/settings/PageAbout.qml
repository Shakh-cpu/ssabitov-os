import QtQuick

Page {
    id: pg
    title: "О системе"
    property var info: []
    // драйверы
    property var drv: ({})
    property bool drvBusy: false
    function refreshDrivers() {
        Sys.root(["drivers", "status"], out => {
            const m = {}
            for (const l of out) { const i = l.indexOf("\t"); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) }
            pg.drv = m
        })
    }
    Component.onCompleted: { refreshDrivers(); loadInfo() }
    function loadInfo() { Sys.q("uname -r; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ //'; nproc; awk '/MemTotal/{printf \"%.1f ГБ\\n\", $2/1048576}' /proc/meminfo; df -h --output=size / | tail -n1 | tr -d ' '; lspci 2>/dev/null | grep -m1 -iE 'vga|3d' | sed 's/.*: //'; uptime -p | sed 's/up //'; swaymsg -t get_outputs -r 2>/dev/null | grep -m1 -o '\"current_mode\": {[^}]*' | grep -o '[0-9]\\{3,4\\}' | head -n2 | paste -sd x", out => pg.info = out) }
    Item {
        width: parent.width; height: 210
        Column {
            anchors.centerIn: parent; spacing: 6
            Image { anchors.horizontalCenter: parent.horizontalCenter; source: Theme.assets + "logo-app.svg"; sourceSize: Qt.size(240, 240); width: 110; height: 110
                NumberAnimation on rotation { from: -20; to: 0; duration: 700; easing.type: Easing.OutBack } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ssabitov OS"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Версия 2.3 «Nova»" + (Sys.isLive ? " · live" : ""); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
        }
    }
    Group {
        title: "Драйверы"
        footer: "Ssabitov основан на Arch Linux: ядро, драйверы Intel и AMD (Mesa), прошивки и микрокод процессора обновляются вместе с системой — всегда самые новые версии. Для видеокарт NVIDIA (GTX 16xx, RTX и новее) ставится официальный драйвер NVIDIA. Прошивки BIOS, SSD и других устройств можно обновить командой «fwupdmgr update»."
        SRow { first: true; icon: "monitor"; iconBg: "#5e5ce6"; title: "Видеокарта"; sub: (pg.drv.gpu || "…").split(";").join("\n") }
        SRow { icon: "chip"; iconBg: "#0a84ff"; title: "Ядро и графика"; sub: "Ядро Linux " + (pg.drv.kernel || "…") + (pg.drv.mesa ? " · Mesa " + pg.drv.mesa : "") }
        SRow {
            icon: "refresh"; iconBg: (pg.drv.need || "") === "" ? "#30d158" : "#ff9f0a"
            title: (pg.drv.need || "") === "" ? "Все драйверы установлены" : "Можно поставить драйверы"
            sub: (pg.drv.need || "") === "" ? "Новые версии приходят с обновлениями системы" : pg.drv.need
            Btn { visible: (pg.drv.need || "") !== "" && !Sys.isLive; text: "Установить"; onClicked: Sys.root(["drivers", "install"]) }
        }
    }
    Group {
        title: "Компьютер"
        SRow {
            first: true; title: "Имя компьютера"; sub: "Под этим именем компьютер виден в сети и по Bluetooth"
            Field { id: hn; width: 180; text: Sys.hostname }
            Btn { text: "Сохранить"; disabled: hn.text === Sys.hostname || !/^[a-zA-Z0-9-]{1,40}$/.test(hn.text); onClicked: Sys.root(["hostname", hn.text], (o, c) => { if (c === 0) { Sys.toast("Имя компьютера изменено"); Sys.refreshIdentity() } }) }
        }
        Repeater {
            model: [["Процессор", (pg.info[1] || "…") + (pg.info[2] ? " · " + pg.info[2] + " потоков" : "")], ["Память", pg.info[3] || "…"], ["Диск", pg.info[4] || "…"], ["Графика", pg.info[5] || "—"], ["Экран", pg.info[7] || "—"], ["Ядро Linux", pg.info[0] || "…"], ["Работает", pg.info[6] || "…"], ["Оболочка", "Ssabitov Shell · Sway · Quickshell"]]
            SRow {
                required property var modelData
                title: modelData[0]
                Text { text: modelData[1]; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12; width: 360; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft }
            }
        }
    }
    Row {
        spacing: 8
        Btn { text: "Скопировать сведения"; onClicked: { Sys.run(["sh", "-c", 'printf "%s" "$1" | wl-copy', "sh", "Ssabitov OS 1.1\n" + pg.info.join("\n")]); Sys.toast("Сведения скопированы") } }
        Btn { text: "Монитор системы"; onClicked: Sys.run(["foot", "-T", "Монитор", "top"]) }
    }
}
