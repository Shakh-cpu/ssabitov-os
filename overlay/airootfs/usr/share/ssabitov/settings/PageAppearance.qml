import QtQuick

Page {
    id: pg
    title: "Внешний вид"
    subtitle: "Тема, цвет акцента, обои и анимации"
    property var walls: []
    property string wall: ""
    readonly property var accents: [["#0a84ff", "Синий"], ["#bf5af2", "Фиолетовый"], ["#ff375f", "Розовый"], ["#ff453a", "Красный"], ["#ff9f0a", "Оранжевый"], ["#ffd60a", "Жёлтый"], ["#30d158", "Зелёный"], ["#8e8e93", "Графит"]]
    Component.onCompleted: {
        pg.loadWalls()
    }
    property var thumbs: ({})
    function isVideo(p) { return /\.(mp4|webm|mkv|mov|m4v)$/i.test(p || "") }
    function thumb(p) { return isVideo(p) ? (thumbs[p] || "") : p }
    function loadWalls() {
        Sys.q('mkdir -p "$HOME/Pictures/Wallpapers"; echo "C:$(cat "$HOME/.config/ssabitov/wallpaper" 2>/dev/null)"; for f in /usr/share/backgrounds/ssabitov/* "$HOME"/Pictures/Wallpapers/*; do [ -f "$f" ] || continue; case "$f" in */lock.png) continue ;; *.[pP][nN][gG]|*.[jJ][pP][gG]|*.[jJ][pP][eE][gG]|*.[wW][eE][bB][pP]) echo "W:$f" ;; *.[mM][pP]4|*.[wW][eE][bB][mM]|*.[mM][kK][vV]|*.[mM][oO][vV]|*.[mM]4[vV]) ssabitov-thumb "$f" | sed "s/^/V:/" ;; esac; done', out => {
            pg.wall = "/usr/share/backgrounds/ssabitov/default.png"
            let l = [], th = {}
            for (const x of out) {
                if (x.startsWith("C:") && x.length > 2) pg.wall = x.slice(2)
                else if (x.startsWith("W:")) l.push(x.slice(2))
                else if (x.startsWith("V:")) { const p = x.slice(2).split("\t"); if (p.length >= 2) { l.push(p[0]); th[p[0]] = p[1] } }
            }
            pg.thumbs = th
            pg.walls = l
        })
    }
    // поставить выбранную картинку: копия кладётся в «Изображения → Wallpapers» (чтобы не пропала), путь записывается как обои
    function useImage(path) {
        Sys.query(["sh", "-c", 'd="$HOME/Pictures/Wallpapers"; mkdir -p "$d" "$HOME/.config/ssabitov"; f="$1"; case "$f" in "$d"/*) t="$f" ;; *) t="$d/$(basename "$f")"; cp -f "$f" "$t" 2>/dev/null || t="$f" ;; esac; printf "%s" "$t" > "$HOME/.config/ssabitov/wallpaper"; echo "$t"', "sh", path],
            out => {
                const t = out[0] || path
                pg.wall = t
                Sys.setWall(t)
                if (pg.walls.indexOf(t) < 0) pg.loadWalls()
                Sys.toast(pg.isVideo(t) ? "Видеообои установлены" : "Обои установлены")
            })
    }
    function setTheme(light) {
        Sys.set("theme", light ? "light" : "dark")
        // цвета заголовков окон под тему
        Sys.sway("theme", light ? [
            "client.focused #e8e8ed #e8e8ed #1d1d1f #e8e8ed #e8e8ed",
            "client.focused_inactive #f2f2f5 #f2f2f5 #8a8e96 #f2f2f5 #f2f2f5",
            "client.unfocused #f2f2f5 #f2f2f5 #8a8e96 #f2f2f5 #f2f2f5"
        ] : [
            "client.focused #2b2e3a #2b2e3a #eef0f6 #2b2e3a #2b2e3a",
            "client.focused_inactive #1d1f27 #1d1f27 #8a90a2 #1d1f27 #1d1f27",
            "client.unfocused #1d1f27 #1d1f27 #8a90a2 #1d1f27 #1d1f27"
        ])
        Sys.sh("for f in \"$HOME/.config/gtk-3.0/settings.ini\" \"$HOME/.config/gtk-4.0/settings.ini\"; do sed -i 's/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=" + (light ? 0 : 1) + "/' \"$f\"; done")
    }

    Group {
        title: "Тема"
        Item {
            width: parent.width; height: 168
            Row {
                anchors.centerIn: parent; spacing: 28
                Repeater {
                    model: [{ t: "Тёмная", l: false }, { t: "Светлая", l: true }]
                    Column {
                        id: th
                        required property var modelData
                        spacing: 8
                        readonly property bool cur: Theme.light === modelData.l
                        Rectangle {
                            width: 170; height: 106; radius: 12
                            color: th.modelData.l ? "#f2f2f7" : "#1c1d24"
                            border.color: th.cur ? Theme.accent : Theme.stroke; border.width: th.cur ? 3 : 1
                            scale: tm.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            Rectangle { x: 10; y: 8; width: parent.width - 20; height: 8; radius: 4; color: th.modelData.l ? "#dcdce2" : "#2c2e38" }
                            Rectangle { x: 18; y: 26; width: 80; height: 56; radius: 7; color: th.modelData.l ? "#ffffff" : "#2b2e3a"; border.color: th.modelData.l ? "#d0d0d6" : "#3a3d4a" }
                            Rectangle { x: 70; y: 38; width: 82; height: 52; radius: 7; color: th.modelData.l ? "#ffffff" : "#33374a"; border.color: Theme.accent }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 12; width: 70; height: 6; radius: 3; color: th.modelData.l ? "#c8c8d0" : "#40445a" }
                            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: pg.setTheme(th.modelData.l) }
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: th.modelData.t; color: th.cur ? Theme.accent : Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.weight: th.cur ? Font.DemiBold : Font.Normal }
                    }
                }
            }
        }
        SRow {
            title: "Цвет акцента"; sub: "Кнопки, переключатели, выделение"
            Repeater {
                model: pg.accents
                Rectangle {
                    required property var modelData
                    readonly property bool cur: Theme.accent.toString().toLowerCase() === modelData[0]
                    width: 22; height: 22; radius: 11; color: modelData[0]
                    border.color: cur ? Theme.fg : "transparent"; border.width: 2
                    scale: am.containsMouse ? 1.18 : 1
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "white"; visible: parent.cur }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: Sys.set("accent", modelData[0]) }
                }
            }
        }
    }
    Group {
        title: "Обои"
        footer: "Свои картинки и видео (MP4, WebM, MKV) кладите в «Изображения → Wallpapers» — они появятся здесь. Видеообои идут без звука и сами встают на паузу, когда их не видно: окно на весь экран, игровой режим, экран блокировки или батарея меньше 20%."
        Item {
            width: parent.width; height: grid.height + 24
            Grid {
                id: grid
                x: 12; y: 12; columns: 4; spacing: 10
                Repeater {
                    model: pg.walls
                    Rectangle {
                        required property var modelData
                        readonly property bool cur: pg.wall === modelData
                        width: (pg.width > 0 ? Math.min(720, pg.width - 56) - 24 - 30 : 600) / 4; height: width * 9 / 16; radius: 9
                        color: Theme.card; border.color: cur ? Theme.accent : "transparent"; border.width: 3
                        scale: wm.containsMouse ? 1.04 : 1
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Image { anchors.fill: parent; anchors.margins: 4; source: pg.thumb(modelData) !== "" ? "file://" + pg.thumb(modelData) : ""; sourceSize: Qt.size(260, 146); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Rectangle {
                            visible: pg.isVideo(modelData)
                            x: 9; y: parent.height - 27; width: vtx.width + 14; height: 19; radius: 9.5; color: "#a6000000"
                            Text { id: vtx; anchors.centerIn: parent; text: "▶ Видео"; color: "white"; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold }
                        }
                        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; onClicked: { pg.wall = modelData; Sys.setWall(modelData) } }
                    }
                }
            }
        }
        SRow {
            title: "Свои обои"; sub: "Любое фото (JPG, PNG, WebP) или видео (MP4, WebM, MKV)"
            Btn { text: "Выбрать фото или видео…"; primary: true; onClicked: if (Sys.imageChooser) { Sys.imageChooser.videos = true; Sys.imageChooser.open(path => pg.useImage(path)) } }
        }
        SRow { title: "Папка с обоями"; Btn { text: "Открыть"; onClicked: Sys.run(["ssabitov-run", "files", Sys.home + "/Pictures/Wallpapers"]) } }
    }
    Group {
        title: "Карусель обоев"
        footer: "Обои сами меняются в случайном порядке — из всех вариантов выше (системные и ваши из «Изображения → Wallpapers»)."
        SRow {
            first: true; icon: "image"; iconBg: "#bf5af2"; title: "Менять обои автоматически"
            sub: Sys.get("wallRotate", false) ? "Каждые " + Sys.get("wallInterval", 15) + " мин., случайно" : "Выключено"
            Toggle { on: Sys.get("wallRotate", false); onToggled: Sys.set("wallRotate", !Sys.get("wallRotate", false)) }
        }
        SRow {
            visible: Sys.get("wallRotate", false)
            title: "Как часто"
            Seg {
                model: ["1 мин", "5 мин", "15 мин", "30 мин", "1 час"]
                current: [1, 5, 15, 30, 60].indexOf(Sys.get("wallInterval", 15))
                onPicked: i => Sys.set("wallInterval", [1, 5, 15, 30, 60][i])
            }
        }
        SRow {
            visible: Sys.get("wallRotate", false)
            title: "Включать в карусель видеообои"; sub: "Видео нагружают слабые компьютеры сильнее картинок"
            Toggle { on: Sys.get("wallRotateVideo", false); onToggled: Sys.set("wallRotateVideo", !Sys.get("wallRotateVideo", false)) }
        }
        SRow {
            visible: Sys.get("wallRotate", false)
            title: "Следующие обои"
            Btn {
                text: "Сменить сейчас"
                onClicked: {
                    const pool = pg.walls.filter(p => p !== pg.wall && (Sys.get("wallRotateVideo", false) || !pg.isVideo(p)))
                    if (pool.length > 0) { const n = pool[Math.floor(Math.random() * pool.length)]; pg.wall = n; Sys.setWall(n) }
                }
            }
        }
    }
    Group {
        title: "Движение"
        SRow {
            first: true; title: "Уменьшить движение"; sub: "Отключает большинство анимаций — для очень слабых компьютеров"
            Toggle { on: Sys.get("reduceMotion", false); onToggled: Sys.set("reduceMotion", !Sys.get("reduceMotion", false)) }
        }
        SRow {
            title: "Режим производительности"
            sub: "«Авто» сам включает лёгкий режим на слабых компьютерах (до 3,5 ГБ памяти, 2 ядра или без видеокарты): короче анимации, без частиц и размытия"
            Seg { model: ["Авто", "Лёгкий", "Полный"]; current: ["auto", "lite", "full"].indexOf(Sys.get("perf", "auto")); onPicked: i => Sys.set("perf", ["auto", "lite", "full"][i]) }
        }
    }
}
