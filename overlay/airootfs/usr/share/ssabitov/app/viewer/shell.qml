// =====================================================================
//  Ssabitov — «Просмотр»: фото и видео
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic
import QtMultimedia

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Просмотр"
        w0: 1100; h0: 720
        color: "#0e0f13"
        cornerRad: 4
        ctrlRight: true

        Item {
            id: root
            anchors.fill: parent
            focus: true
            readonly property var imgExt: ["jpg", "jpeg", "png", "webp", "gif", "bmp", "svg", "avif", "tiff", "ico"]
            readonly property var vidExt: ["mp4", "mkv", "webm", "mov", "avi", "m4v", "mpeg", "mpg", "3gp"]
            function extOf(p) { const d = p.lastIndexOf("."); return d > 0 ? p.substring(d + 1).toLowerCase() : "" }
            function isVideo(p) { return vidExt.indexOf(extOf(p)) !== -1 }
            function url(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
            function base(p) { return p.substring(p.lastIndexOf("/") + 1) }

            property var files: []
            property int idx: -1
            readonly property string cur: idx >= 0 && idx < files.length ? files[idx] : ""
            readonly property bool video: cur !== "" && isVideo(cur)
            property bool library: App.arg === ""
            property bool uiShown: true
            property string info: ""

            Component.onCompleted: {
                if (App.arg !== "") {
                    const dir = App.arg.substring(0, App.arg.lastIndexOf("/"))
                    App.qa('find "$1" -maxdepth 1 -type f -printf "%f\\n"', [dir], out => {
                        const l = out.filter(n => imgExt.indexOf(extOf(n)) !== -1 || vidExt.indexOf(extOf(n)) !== -1).sort((a, b) => a.localeCompare(b, undefined, { numeric: true })).map(n => dir + "/" + n)
                        root.files = l.length ? l : [App.arg]
                        root.idx = Math.max(0, root.files.indexOf(App.arg))
                    })
                } else loadLibrary()
            }
            // медиатека: последние фото и видео из «Изображений», «Видео», «Загрузок» и «Рабочего стола»
            property var lib: []
            function loadLibrary() {
                App.qa('for d in "$@"; do [ -d "$d" ] && find "$d" -maxdepth 4 -type f \\( ' + imgExt.concat(vidExt).map(e => '-iname "*.' + e + '"').join(" -o ") + ' \\) -printf "%T@\\t%p\\n"; done 2>/dev/null | sort -rn | head -n 600 | cut -f2-',
                       [App.home + "/Pictures", App.home + "/Videos", App.home + "/Downloads", App.home + "/Desktop"], out => { root.lib = out; root.files = out })
            }
            function goLibrary() { player.stop(); library = true; if (lib.length === 0) loadLibrary(); else files = lib }
            function openAt(i) { idx = i; library = false; zoomReset() }
            function next() { if (files.length) { idx = (idx + 1) % files.length; zoomReset() } }
            function prev() { if (files.length) { idx = (idx - 1 + files.length) % files.length; zoomReset() } }
            onCurChanged: {
                info = ""
                if (cur !== "") App.qa('stat -c %s -- "$1"', [cur], out => root.info = App.humanSize(+out[0] || 0))
                win.title = cur !== "" && !library ? base(cur) + " — Просмотр" : "Просмотр"
            }

            // ---------- медиатека ----------
            Item {
                anchors.fill: parent
                visible: opacity > 0; opacity: root.library ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Rectangle { anchors.fill: parent; color: Theme.window }
                Text { x: 24; y: 18; text: "Медиатека"; color: Theme.fg; font.family: "Noto Serif"; font.pixelSize: 34; font.weight: Font.Bold; font.italic: true }
                Text { x: 26; y: 54; text: root.lib.length + " фото и видео"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                GridView {
                    ScrollBar.vertical: ThinBar {}
                    id: lg
                    anchors.fill: parent; anchors.topMargin: 84; anchors.leftMargin: 20; anchors.rightMargin: 20
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    readonly property int cols: Math.max(3, Math.floor(width / 190))
                    cellWidth: width / cols; cellHeight: cellWidth * 0.75
                    model: root.lib
                    delegate: Item {
                        id: tile
                        required property string modelData
                        required property int index
                        width: lg.cellWidth; height: lg.cellHeight
                        Rectangle {
                            anchors.fill: parent; anchors.margins: 3; radius: 2; color: Theme.card; clip: true
                            Image { anchors.fill: parent; source: root.isVideo(tile.modelData) ? "" : root.url(tile.modelData); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(380, 380); cache: true
                                opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
                            Glyph { anchors.centerIn: parent; visible: root.isVideo(tile.modelData); name: "filmstrip"; size: 34; color: Theme.dim }
                            Rectangle { visible: root.isVideo(tile.modelData); anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; width: 24; height: 24; radius: 12; color: "#88000000"
                                Glyph { anchors.centerIn: parent; name: "play"; size: 15; color: "white" } }
                            scale: tm.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                        }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: root.openAt(tile.index) }
                    }
                }
                Column { anchors.centerIn: parent; visible: root.lib.length === 0; spacing: 8
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "image_multiple_outline"; size: 56; color: Theme.faint }
                    Text { text: "Положите фото и видео в папку «Изображения» или «Видео»"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 14 } }
            }

            // ---------- просмотр ----------
            Item {
                id: stage
                anchors.fill: parent
                visible: !root.library
                clip: true
                // фото: масштаб колесом, перетаскивание, двойной клик — 100 % / вписать
                property real zoom: 1
                property real panX: 0
                property real panY: 0
                property int rot: 0
                Image {
                    id: photo
                    visible: !root.video && root.cur !== ""
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: stage.panX; anchors.verticalCenterOffset: stage.panY
                    width: parent.width; height: parent.height
                    source: !root.video && root.cur !== "" ? root.url(root.cur) : ""
                    fillMode: Image.PreserveAspectFit; asynchronous: true; smooth: true; mipmap: true; autoTransform: true
                    sourceSize: Qt.size(Math.max(2560, parent.width * stage.zoom * 1.5), Math.max(2560, parent.height * stage.zoom * 1.5))
                    scale: stage.zoom; rotation: stage.rot
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                    Behavior on rotation { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                }
                AnimatedImage { anchors.fill: parent; visible: root.extOf(root.cur) === "gif" && !root.video; source: visible ? root.url(root.cur) : ""; fillMode: Image.PreserveAspectFit; playing: visible }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.video
                    property point last
                    cursorShape: stage.zoom > 1 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                    onPressed: m => last = Qt.point(m.x, m.y)
                    onPositionChanged: m => { if (pressed && stage.zoom > 1) { stage.panX += m.x - last.x; stage.panY += m.y - last.y; last = Qt.point(m.x, m.y) } root.poke() }
                    onDoubleClicked: { if (stage.zoom > 1) root.zoomReset(); else stage.zoom = 2.5 }
                    onWheel: w => { if (w.modifiers & Qt.ControlModifier || true) { stage.zoom = Math.max(1, Math.min(12, stage.zoom * (w.angleDelta.y > 0 ? 1.15 : 1 / 1.15))); if (stage.zoom === 1) { stage.panX = 0; stage.panY = 0 } } }
                    hoverEnabled: true
                }

                // видео
                MediaPlayer {
                    id: player
                    source: root.video ? root.url(root.cur) : ""
                    videoOutput: vout
                    audioOutput: AudioOutput { id: aout; volume: 0.8 }
                    onSourceChanged: if (source != "") play()
                }
                VideoOutput { id: vout; anchors.fill: parent; visible: root.video }
                MouseArea { anchors.fill: parent; enabled: root.video; hoverEnabled: true; onPositionChanged: root.poke()
                    onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
                    onDoubleClicked: win.visible = true }
                // большой значок паузы
                Rectangle {
                    anchors.centerIn: parent; width: 84; height: 84; radius: 42; color: "#77000000"
                    visible: root.video; opacity: player.playbackState !== MediaPlayer.PlayingState ? 1 : 0
                    scale: opacity ? 1 : 1.4
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                    Glyph { anchors.centerIn: parent; anchors.horizontalCenterOffset: 3; name: "play"; size: 46; color: "white" }
                }
            }
            function zoomReset() { stage.zoom = 1; stage.panX = 0; stage.panY = 0; stage.rot = 0 }
            function poke() { uiShown = true; hideUi.restart() }
            Timer { id: hideUi; interval: 2600; onTriggered: if (root.video && player.playbackState === MediaPlayer.PlayingState) root.uiShown = false }

            // верхняя панель
            Rectangle {
                id: topBar
                visible: !root.library
                width: parent.width; height: 50
                gradient: Gradient { GradientStop { position: 0; color: "#cc000000" } GradientStop { position: 1; color: "#00000000" } }
                opacity: root.uiShown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Row {
                    x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    IconBtn { icon: "view_grid_outline"; ink: "white"; onClicked: root.goLibrary() }
                    Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: root.base(root.cur); color: "white"; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 10; text: (root.idx + 1) + " из " + root.files.length + (root.info ? "  ·  " + root.info : "") + (photo.implicitWidth && !root.video ? "  ·  " + photo.implicitWidth + "×" + photo.implicitHeight : ""); color: "#bbffffff"; font.family: Theme.font; font.pixelSize: 12 }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    IconBtn { visible: !root.video; icon: "magnify_minus_outline"; ink: "white"; onClicked: stage.zoom = Math.max(1, stage.zoom / 1.4) }
                    Text { visible: !root.video; anchors.verticalCenter: parent.verticalCenter; width: 46; horizontalAlignment: Text.AlignHCenter; text: Math.round(stage.zoom * 100) + "%"; color: "white"; font.family: Theme.font; font.pixelSize: 12 }
                    IconBtn { visible: !root.video; icon: "magnify_plus_outline"; ink: "white"; onClicked: stage.zoom = Math.min(12, stage.zoom * 1.4) }
                    IconBtn { visible: !root.video; icon: "rotate_right"; ink: "white"; onClicked: stage.rot += 90 }
                    IconBtn { visible: !root.video; icon: "wallpaper"; ink: "white"; onClicked: { App.portal("wallpaper", root.cur); toast.show("Обои установлены") } }
                    IconBtn { icon: "folder_open_outline"; ink: "white"; onClicked: App.portal("reveal", root.cur) }
                    IconBtn { icon: "trash_can_outline"; ink: "white"; onClicked: sheet.ask("Удалить «" + root.base(root.cur) + "»?", "Файл будет перемещён в корзину.", "В корзину", true, false, "", () => root.trashCur()) }
                }
            }
            function trashCur() {
                const p = cur; player.stop(); App.portal("trash", p)
                const l = files.slice(); l.splice(idx, 1); files = l
                if (lib.indexOf(p) !== -1) { const k = lib.slice(); k.splice(k.indexOf(p), 1); lib = k }
                if (files.length === 0) library = true; else idx = Math.min(idx, files.length - 1)
                toast.show("Перемещено в корзину")
            }
            // стрелки
            component Arrow: Rectangle {
                property bool isLeft: true
                signal hit()
                visible: !root.library && root.files.length > 1
                anchors.verticalCenter: parent.verticalCenter
                width: 44; height: 44; radius: 22; color: am.containsMouse ? "#99000000" : "#55000000"
                opacity: root.uiShown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Glyph { anchors.centerIn: parent; name: parent.isLeft ? "chevron_left" : "chevron_right"; size: 28; color: "white" }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: parent.hit() }
            }
            Arrow { x: 14; isLeft: true; onHit: root.prev() }
            Arrow { anchors.right: parent.right; anchors.rightMargin: 14; isLeft: false; onHit: root.next() }

            // нижняя панель: управление видео или лента миниатюр
            Rectangle {
                id: bottom
                visible: !root.library
                anchors.bottom: parent.bottom; width: parent.width; height: root.video ? 76 : 86
                gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#dd000000" } }
                opacity: root.uiShown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                // видео
                Item {
                    visible: root.video; anchors.fill: parent; anchors.margins: 16; anchors.topMargin: 20
                    Row {
                        id: vctl; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        IconBtn { icon: player.playbackState === MediaPlayer.PlayingState ? "pause" : "play"; size: 22; ink: "white"; onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play() }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: root.tm(player.position) + " / " + root.tm(player.duration); color: "white"; font.family: Theme.font; font.pixelSize: 12; font.features: { "tnum": 1 } }
                    }
                    MiniSlider { id: seek; anchors.left: vctl.right; anchors.leftMargin: 14; anchors.right: vr.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        value: player.duration > 0 ? player.position / player.duration : 0; onMoved: v => player.position = v * player.duration }
                    Row {
                        id: vr; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 42; height: 24; radius: 6; color: "#33ffffff"
                            Text { anchors.centerIn: parent; text: player.playbackRate + "×"; color: "white"; font.family: Theme.font; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; onClicked: { const r = [0.5, 1, 1.25, 1.5, 2]; player.playbackRate = r[(r.indexOf(player.playbackRate) + 1) % r.length] } } }
                        IconBtn { icon: aout.muted || aout.volume === 0 ? "volume_off" : "volume_high"; ink: "white"; onClicked: aout.muted = !aout.muted }
                        MiniSlider { width: 80; anchors.verticalCenter: parent.verticalCenter; value: aout.volume; onMoved: v => { aout.volume = v; aout.muted = false } }
                    }
                }
                // лента миниатюр
                ListView {
                    id: strip
                    visible: !root.video
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 40, root.files.length * 58); height: 52
                    orientation: ListView.Horizontal; spacing: 6; clip: true
                    model: root.files
                    currentIndex: root.idx
                    highlightMoveDuration: Theme.normal
                    preferredHighlightBegin: width / 2 - 26; preferredHighlightEnd: width / 2 + 26; highlightRangeMode: ListView.ApplyRange
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        width: index === root.idx ? 60 : 46; height: 52; radius: 5; color: "#33ffffff"; clip: true
                        border.color: index === root.idx ? "white" : "transparent"; border.width: 2
                        Behavior on width { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                        Image { anchors.fill: parent; anchors.margins: 2; source: root.isVideo(modelData) ? "" : root.url(modelData); fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(120, 120); asynchronous: true }
                        Glyph { anchors.centerIn: parent; visible: root.isVideo(modelData); name: "play"; size: 18; color: "white" }
                        MouseArea { anchors.fill: parent; onClicked: { root.idx = index; root.zoomReset() } }
                    }
                }
            }
            function tm(ms) { const s = Math.floor(ms / 1000); return Math.floor(s / 60) + ":" + App.pad(s % 60) }

            Keys.onPressed: e => {
                if (sheet.shown) return
                if (root.library) return
                if (e.key === Qt.Key_Escape) root.goLibrary()
                else if (e.key === Qt.Key_Space && root.video) player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
                else if (e.key === Qt.Key_Left) { if (root.video) player.position = Math.max(0, player.position - 5000); else root.prev() }
                else if (e.key === Qt.Key_Right) { if (root.video) player.position = Math.min(player.duration, player.position + 5000); else root.next() }
                else if (e.key === Qt.Key_PageUp) root.prev()
                else if (e.key === Qt.Key_PageDown || e.key === Qt.Key_Space) root.next()
                else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) stage.zoom = Math.min(12, stage.zoom * 1.25)
                else if (e.key === Qt.Key_Minus) stage.zoom = Math.max(1, stage.zoom / 1.25)
                else if (e.key === Qt.Key_0) root.zoomReset()
                else if (e.key === Qt.Key_R) stage.rot += 90
                else if (e.key === Qt.Key_M) aout.muted = !aout.muted
                else if (e.key === Qt.Key_Up && root.video) aout.volume = Math.min(1, aout.volume + 0.1)
                else if (e.key === Qt.Key_Down && root.video) aout.volume = Math.max(0, aout.volume - 0.1)
                else if (e.key === Qt.Key_Delete) sheet.ask("Удалить «" + root.base(root.cur) + "»?", "Файл будет перемещён в корзину.", "В корзину", true, false, "", () => root.trashCur())
                else return
                e.accepted = true
                root.poke()
            }
            Sheet { id: sheet }
            Rectangle {
                id: toast
                property string text: ""
                property bool on: false
                anchors.horizontalCenter: parent.horizontalCenter
                y: on ? 64 : -40
                width: tt.width + 30; height: 34; radius: 17; z: 990; opacity: on ? 1 : 0
                color: "#eef2f2f7"
                Behavior on y { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack; easing.overshoot: Theme.overshoot } }
                Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                Text { id: tt; anchors.centerIn: parent; text: toast.text; color: "#1d1d1f"; font.family: Theme.font; font.pixelSize: 12 }
                function show(t) { text = t; on = true; th.restart() }
                Timer { id: th; interval: 2000; onTriggered: toast.on = false }
            }
        }
    }
}
