// =====================================================================
//  Ssabitov — «Погода»: сейчас, по часам, на 10 дней, качество воздуха
// =====================================================================
import Quickshell
import QtQuick
import QtQuick.Controls.Basic

ShellRoot {
    AppWindow {
        id: win
        appTitle: "Погода"
        w0: 1080; h0: 720
        color: "#1b2433"
        cornerRad: 30

        Item {
            id: root
            anchors.fill: parent
            focus: true
            property var places: []          // {name, lat, lon, admin}
            property var wdata: ({})         // ключ → ответ API
            property var aq: ({})
            property int sel: 0
            property string err: ""
            property bool loading: false
            property double lastOk: 0
            readonly property var place: places[sel] || null
            function key(p) { return p.lat.toFixed(3) + "," + p.lon.toFixed(3) }
            readonly property var d: place ? wdata[key(place)] || null : null
            readonly property var a: place ? aq[key(place)] || null : null
            readonly property var inf: d ? Wx.info(d.current.weather_code) : ["", "", "", "clear"]
            readonly property bool day: d ? d.current.is_day === 1 : true
            readonly property var skyC: Wx.sky(inf[3], day)

            Component.onCompleted: App.load("weather.json", null, s => {
                root.places = s && s.places && s.places.length ? s.places : [{ name: "Алматы", lat: 43.2567, lon: 76.9286, admin: "Казахстан" }, { name: "Астана", lat: 51.1801, lon: 71.446, admin: "Казахстан" }]
                if (s && s.cache) root.wdata = s.cache          // показываем прошлые данные сразу, без интернета
                if (s && s.sel < root.places.length) root.sel = s.sel
                root.refreshAll()
            })
            function persist() { App.save("weather.json", { places: places, sel: sel, cache: wdata }) }
            onSelChanged: persist()
            function refreshAll() { for (const p of places) refresh(p) }
            function refresh(p) {
                loading = true
                Wx.forecast(p.lat, p.lon, (r, e) => {
                    loading = false
                    if (!r) { err = e; return }
                    err = ""; lastOk = Date.now(); const dd = Object.assign({}, wdata); dd[key(p)] = r; wdata = dd; persist()
                })
                Wx.airq(p.lat, p.lon, (r, e) => { if (r) { const q = Object.assign({}, aq); q[key(p)] = r; aq = q } })
            }
            // вернулись к окну (или оно показалось из памяти) — если была ошибка или данные старые, обновить сразу
            function recheck() { if (!loading && (err !== "" || Date.now() - lastOk > 5 * 60 * 1000)) refreshAll() }
            Connections { target: win; function onActiveChanged() { if (win.active) root.recheck() } function onVisibleChanged() { if (win.visible) root.recheck() } }
            Timer { interval: err !== "" ? 20 * 1000 : 15 * 60 * 1000; running: true; repeat: true; onTriggered: root.refreshAll() }
            function addPlace(p) {
                const i = places.findIndex(x => Math.abs(x.lat - p.lat) < 0.01 && Math.abs(x.lon - p.lon) < 0.01)
                if (i >= 0) { sel = i; return }
                places = places.concat([p]); sel = places.length - 1; refresh(p); persist()
            }
            function removePlace(i) { if (places.length <= 1) return; const l = places.slice(); l.splice(i, 1); places = l; sel = Math.min(sel, l.length - 1); persist() }
            // местное время города
            property var now: new Date()
            Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now = new Date() }
            function localTime(dd) { if (!dd) return ""; const t = new Date(root.now.getTime() + root.now.getTimezoneOffset() * 60000 + dd.utc_offset_seconds * 1000); return App.pad(t.getHours()) + ":" + App.pad(t.getMinutes()) }
            function t(v) { return Math.round(v) + "°" }
            function hhmm(iso) { return iso ? iso.substring(11, 16) : "" }

            // ---------- фон с плавной сменой и осадками ----------
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: root.skyC[0]; Behavior on color { ColorAnimation { duration: 900 } } }
                    GradientStop { position: 1; color: root.skyC[1]; Behavior on color { ColorAnimation { duration: 900 } } }
                }
            }
            // солнце / луна
            Rectangle {
                visible: root.inf[3] === "clear" || root.inf[3] === "cloudy"
                x: root.width * 0.78; y: -60; width: 260; height: 260; radius: 130
                color: root.day ? "#55fff4c2" : "#22e8eeff"
                SequentialAnimation on scale { running: !Theme.lite; loops: Animation.Infinite; NumberAnimation { to: 1.08; duration: 4000; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 4000; easing.type: Easing.InOutSine } }
            }
            // облака
            Repeater {
                model: Theme.lite || ["cloudy", "overcast", "rain", "storm", "snow"].indexOf(root.inf[3]) === -1 ? 0 : 4
                Glyph {
                    required property int index
                    name: "cloud_outline"; size: 140 + index * 40; color: "white"; opacity: 0.06 + index * 0.02
                    y: 40 + index * 70
                    NumberAnimation on x { from: -300 - index * 200; to: root.width + 100; duration: 60000 + index * 15000; loops: Animation.Infinite }
                }
            }
            // дождь и снег
            Repeater {
                model: Theme.lite ? 0 : (root.inf[3] === "rain" || root.inf[3] === "storm" ? 70 : root.inf[3] === "snow" ? 60 : 0)
                Rectangle {
                    id: drop
                    required property int index
                    readonly property bool snow: root.inf[3] === "snow"
                    width: snow ? 5 : 1.5; height: snow ? 5 : 16; radius: snow ? 2.5 : 1
                    color: "white"; opacity: snow ? 0.7 : 0.35
                    x: (index * 137.5) % root.width; rotation: snow ? 0 : 12
                    NumberAnimation on y { from: -20 - (drop.index * 53) % 400; to: root.height + 20; duration: (drop.snow ? 7000 : 900) + (drop.index * 97) % (drop.snow ? 4000 : 500); loops: Animation.Infinite }
                }
            }

            // ---------- боковая панель городов ----------
            Rectangle {
                id: side
                width: 280; height: parent.height; color: "#33000000"
                SrchField { id: q; x: 14; y: 14; width: parent.width - 28; placeholder: "Поиск города"; onTextChanged: searchT.restart() }
                Timer { id: searchT; interval: 350; onTriggered: if (q.text.trim().length >= 2) Wx.search(q.text.trim(), (r, e) => results.model = r && r.results ? r.results : []); else results.model = [] }
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: plist
                    visible: q.text === ""
                    anchors.fill: parent; anchors.topMargin: 54; anchors.leftMargin: 10; anchors.rightMargin: 10
                    spacing: 8; clip: true; boundsBehavior: Flickable.StopAtBounds
                    model: root.places
                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal } NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.spring; easing.type: Easing.OutBack } }
                    delegate: Rectangle {
                        id: pc
                        required property var modelData
                        required property int index
                        readonly property var dd: root.wdata[root.key(modelData)] || null
                        readonly property var ii: dd ? Wx.info(dd.current.weather_code) : ["", "", "", "clear"]
                        readonly property var cc: Wx.sky(ii[3], dd ? dd.current.is_day === 1 : true)
                        width: plist.width; height: 96; radius: 24
                        gradient: Gradient { GradientStop { position: 0; color: pc.cc[0] } GradientStop { position: 1; color: pc.cc[1] } }
                        border.color: root.sel === index ? "white" : "#22ffffff"; border.width: root.sel === index ? 2 : 1
                        scale: pm.pressed ? 0.97 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } }
                        Column { x: 14; y: 12; spacing: 2
                            Text { text: pc.modelData.name; color: "white"; font.family: Theme.font; font.pixelSize: 16; font.weight: Font.Bold }
                            Text { text: root.localTime(pc.dd); color: "#ddffffff"; font.family: Theme.font; font.pixelSize: 11 } }
                        Text { anchors.right: parent.right; anchors.rightMargin: 14; y: 6; text: pc.dd ? root.t(pc.dd.current.temperature_2m) : "—"; color: "white"; font.family: Theme.font; font.pixelSize: 38; font.weight: Font.Light }
                        Text { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; width: parent.width * 0.55; elide: Text.ElideRight; text: pc.ii[0]; color: "#eeffffff"; font.family: Theme.font; font.pixelSize: 11 }
                        Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: pc.dd ? "Макс.: " + root.t(pc.dd.daily.temperature_2m_max[0]) + ", мин.: " + root.t(pc.dd.daily.temperature_2m_min[0]) : ""; color: "#eeffffff"; font.family: Theme.font; font.pixelSize: 11 }
                        MouseArea { id: pm; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { if (m.button === Qt.RightButton) { const p = mapToItem(root, m.x, m.y); menu.popup(p.x, p.y, [{ text: "Обновить", icon: "refresh", action: () => root.refresh(pc.modelData) }, { text: "Удалить", icon: "trash_can_outline", danger: true, disabled: root.places.length <= 1, action: () => root.removePlace(pc.index) }]) } else root.sel = pc.index } }
                    }
                    footer: Column {
                        width: plist.width; topPadding: 14; spacing: 6
                        Text { text: "Города Казахстана"; color: "#ccffffff"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; leftPadding: 4 }
                        Flow {
                            width: parent.width; spacing: 6
                            Repeater { model: Wx.kz.filter(c => !root.places.some(p => p.name === c[0]))
                                Rectangle { required property var modelData; width: kt.width + 18; height: 26; radius: 13; color: km.containsMouse ? "#44ffffff" : "#22ffffff"
                                    Text { id: kt; anchors.centerIn: parent; text: "+ " + modelData[0]; color: "white"; font.family: Theme.font; font.pixelSize: 11 }
                                    MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onClicked: root.addPlace({ name: modelData[0], lat: modelData[1], lon: modelData[2], admin: "Казахстан" }) } } }
                        }
                    }
                }
                ListView {
                    ScrollBar.vertical: ThinBar {}
                    id: results
                    visible: q.text !== ""
                    anchors.fill: parent; anchors.topMargin: 54; anchors.leftMargin: 10; anchors.rightMargin: 10; clip: true
                    model: []
                    delegate: Rectangle {
                        required property var modelData
                        width: results.width; height: 48; radius: 9; color: rm.containsMouse ? "#33ffffff" : "transparent"
                        Column { x: 10; anchors.verticalCenter: parent.verticalCenter
                            Text { text: modelData.name; color: "white"; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { text: [modelData.admin1, modelData.country].filter(x => x).join(", "); color: "#ccffffff"; font.family: Theme.font; font.pixelSize: 11 } }
                        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.addPlace({ name: modelData.name, lat: modelData.latitude, lon: modelData.longitude, admin: modelData.country || "" }); q.text = "" } }
                    }
                    Text { anchors.centerIn: parent; visible: results.count === 0; text: "Ничего не найдено"; color: "#aaffffff"; font.family: Theme.font; font.pixelSize: 13 }
                }
            }

            // ---------- основная часть ----------
            Flickable {
                ScrollBar.vertical: ThinBar {}
                id: main
                anchors.left: side.right; anchors.right: parent.right; height: parent.height
                contentHeight: col.height + 40; clip: true; boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: col; width: Math.min(main.width - 48, 760); x: (main.width - width) / 2; y: 24; spacing: 14
                    // заголовок
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: 0
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.place ? root.place.name : ""; color: "white"; font.family: Theme.font; font.pixelSize: 32; font.weight: Font.Medium }
                        Text { id: bigT; anchors.horizontalCenter: parent.horizontalCenter; text: root.d ? root.t(root.d.current.temperature_2m) : "—"; color: "white"; font.family: Theme.font; font.pixelSize: 96; font.weight: Font.Thin
                            Behavior on text { SequentialAnimation { NumberAnimation { target: bigT; property: "opacity"; to: 0; duration: 120 } PropertyAction {} NumberAnimation { target: bigT; property: "opacity"; to: 1; duration: Theme.slow } } } }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.inf[0]; color: "#eeffffff"; font.family: Theme.font; font.pixelSize: 18; font.weight: Font.Medium }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.d ? "Макс.: " + root.t(root.d.daily.temperature_2m_max[0]) + ", мин.: " + root.t(root.d.daily.temperature_2m_min[0]) : ""; color: "#eeffffff"; font.family: Theme.font; font.pixelSize: 15 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; topPadding: 6; visible: root.err !== ""; text: root.err + (root.d ? " · показаны последние данные" : ""); color: "#ffd60a"; font.family: Theme.font; font.pixelSize: 12 }
                    }
                    component Card: Rectangle {
                        property string title; property string icon
                        default property alias body: cb.data
                        width: parent ? parent.width : 100; height: cb.childrenRect.height + 50; radius: 28; color: "#26ffffff"; border.color: "#33ffffff"
                        Row { x: 14; y: 12; spacing: 6
                            Glyph { name: parent.parent.icon; size: 13; color: "#bbffffff" }
                            Text { text: parent.parent.title.toUpperCase(); color: "#bbffffff"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold } }
                        Rectangle { x: 14; y: 34; width: parent.width - 28; height: 1; color: "#22ffffff" }
                        Item { id: cb; x: 14; y: 42; width: parent.width - 28 }
                    }
                    // по часам
                    Card {
                        title: "Почасовой прогноз"; icon: "clock_outline"
                        ListView {
                            width: parent.width; height: 100; orientation: ListView.Horizontal; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                            model: {
                                if (!root.d) return []
                                const h = root.d.hourly, cur = root.d.current.time.substring(0, 13), i0 = Math.max(0, h.time.findIndex(t => t.substring(0, 13) === cur))
                                const out = []
                                for (let i = i0; i < Math.min(h.time.length, i0 + 25); i++) out.push({ t: i === i0 ? "Сейчас" : h.time[i].substring(11, 13), temp: h.temperature_2m[i], code: h.weather_code[i], pp: h.precipitation_probability[i], day: h.is_day[i] })
                                return out
                            }
                            delegate: Column {
                                required property var modelData
                                width: 54; spacing: 8
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: "white"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
                                Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: Wx.info(modelData.code)[modelData.day ? 1 : 2]; size: 24; color: "white" }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.pp >= 20 ? modelData.pp + "%" : " "; color: "#7fd3ff"; font.family: Theme.font; font.pixelSize: 10 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.t(modelData.temp); color: "white"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Medium }
                            }
                        }
                    }
                    // на 10 дней
                    Card {
                        title: "Прогноз на 10 дней"; icon: "calendar"
                        Column {
                            width: parent.width
                            readonly property real lo: root.d ? Math.min(...root.d.daily.temperature_2m_min) : 0
                            readonly property real hi: root.d ? Math.max(...root.d.daily.temperature_2m_max) : 1
                            Repeater {
                                model: root.d ? root.d.daily.time.length : 0
                                Item {
                                    id: dr
                                    required property int index
                                    readonly property var dd: root.d.daily
                                    width: parent.width; height: 44
                                    Rectangle { visible: dr.index > 0; width: parent.width; height: 1; color: "#18ffffff" }
                                    Text { y: 13; width: 90; text: dr.index === 0 ? "Сегодня" : new Date(dr.dd.time[dr.index] + "T12:00").toLocaleDateString(Qt.locale("ru_RU"), "ddd, d"); color: "white"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Medium; font.capitalization: Font.Capitalize }
                                    Column { x: 100; anchors.verticalCenter: parent.verticalCenter; width: 40
                                        Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: Wx.info(dr.dd.weather_code[dr.index])[1]; size: 22; color: "white" }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: dr.dd.precipitation_probability_max[dr.index] >= 30; text: dr.dd.precipitation_probability_max[dr.index] + "%"; color: "#7fd3ff"; font.family: Theme.font; font.pixelSize: 9 } }
                                    Text { x: 160; y: 13; width: 44; horizontalAlignment: Text.AlignRight; text: root.t(dr.dd.temperature_2m_min[dr.index]); color: "#bbffffff"; font.family: Theme.font; font.pixelSize: 15 }
                                    // полоса диапазона температур (как в macOS)
                                    Rectangle {
                                        id: track; x: 216; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 216 - 60; height: 5; radius: 2.5; color: "#26000000"
                                        readonly property real span: Math.max(1, dr.parent.hi - dr.parent.lo)
                                        Rectangle {
                                            x: track.width * (dr.dd.temperature_2m_min[dr.index] - dr.parent.lo) / track.span
                                            width: Math.max(8, track.width * (dr.dd.temperature_2m_max[dr.index] - dr.dd.temperature_2m_min[dr.index]) / track.span)
                                            height: parent.height; radius: 2.5
                                            gradient: Gradient { orientation: Gradient.Horizontal
                                                GradientStop { position: 0; color: dr.dd.temperature_2m_min[dr.index] < 0 ? "#5ac8fa" : dr.dd.temperature_2m_min[dr.index] < 15 ? "#34c759" : "#ffcc00" }
                                                GradientStop { position: 1; color: dr.dd.temperature_2m_max[dr.index] < 0 ? "#64d2ff" : dr.dd.temperature_2m_max[dr.index] < 15 ? "#a4e05b" : dr.dd.temperature_2m_max[dr.index] < 28 ? "#ff9f0a" : "#ff453a" } }
                                        }
                                        Rectangle { visible: dr.index === 0 && root.d; width: 7; height: 7; radius: 3.5; color: "white"; border.color: "#55000000"; anchors.verticalCenter: parent.verticalCenter
                                            x: root.d ? track.width * (root.d.current.temperature_2m - dr.parent.lo) / track.span - 3.5 : 0 }
                                    }
                                    Text { anchors.right: parent.right; y: 13; width: 44; horizontalAlignment: Text.AlignRight; text: root.t(dr.dd.temperature_2m_max[dr.index]); color: "white"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Medium }
                                }
                            }
                        }
                    }
                    // плитки подробностей
                    Grid {
                        id: tiles
                        width: parent.width; columns: width > 640 ? 4 : 2; spacing: 14
                        readonly property real tw: (width - (columns - 1) * spacing) / columns
                        component Tile: Rectangle {
                            property string title; property string icon; property string big; property string sub
                            default property alias extra: ex.data
                            width: tiles.tw; height: tiles.tw * 0.9; radius: 28; color: "#26ffffff"; border.color: "#33ffffff"
                            Row { x: 12; y: 12; spacing: 5
                                Glyph { name: parent.parent.icon; size: 13; color: "#bbffffff" }
                                Text { text: parent.parent.title.toUpperCase(); color: "#bbffffff"; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold } }
                            Text { x: 12; y: 34; text: parent.big; color: "white"; font.family: Theme.font; font.pixelSize: 30; font.weight: Font.Medium }
                            Item { id: ex; x: 12; y: 76; width: parent.width - 24; height: parent.height - 110 }
                            Text { x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; width: parent.width - 24; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: parent.sub; color: "#eeffffff"; font.family: Theme.font; font.pixelSize: 11 }
                        }
                        Tile { title: "Качество воздуха"; icon: "speedometer"
                            big: root.a ? Math.round(root.a.current.us_aqi) : "—"
                            sub: root.a ? Wx.aqiText(root.a.current.us_aqi) + " · PM2.5: " + Math.round(root.a.current.pm2_5) : "Нет данных"
                            Rectangle { width: parent.width; height: 5; radius: 2.5; y: 8
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#30d158" } GradientStop { position: 0.35; color: "#ffd60a" } GradientStop { position: 0.6; color: "#ff9f0a" } GradientStop { position: 0.8; color: "#ff453a" } GradientStop { position: 1; color: "#bf5af2" } }
                                Rectangle { visible: !!root.a; width: 9; height: 9; radius: 4.5; color: "white"; border.color: "#55000000"; anchors.verticalCenter: parent.verticalCenter; x: root.a ? parent.width * Math.min(1, root.a.current.us_aqi / 300) - 4.5 : 0 } } }
                        Tile { title: "Ощущается"; icon: "thermometer"; big: root.d ? root.t(root.d.current.apparent_temperature) : "—"
                            sub: !root.d ? "" : Math.abs(root.d.current.apparent_temperature - root.d.current.temperature_2m) < 2 ? "Как на самом деле" : (root.d.current.apparent_temperature < root.d.current.temperature_2m ? "Из-за ветра кажется холоднее" : "Из-за влажности кажется теплее") }
                        Tile { title: "Ветер"; icon: "weather_windy"; big: root.d ? root.d.current.wind_speed_10m.toFixed(1).replace(".", ",") + " м/с" : "—"
                            sub: root.d ? "Направление: " + Wx.windDir(root.d.current.wind_direction_10m) + " · порывы " + Math.round(root.d.current.wind_gusts_10m) + " м/с" : ""
                            Glyph { anchors.centerIn: parent; name: "navigation_variant"; size: 30; color: "white"; rotation: root.d ? root.d.current.wind_direction_10m + 180 : 0
                                Behavior on rotation { NumberAnimation { duration: Theme.spring; easing.type: Easing.OutBack } } } }
                        Tile { title: "Влажность"; icon: "water_percent"; big: root.d ? root.d.current.relative_humidity_2m + "%" : "—"
                            sub: root.d ? "Облачность " + root.d.current.cloud_cover + "%" : "" }
                        Tile { title: "УФ-индекс"; icon: "weather_sunny"; big: root.d ? Math.round(root.d.daily.uv_index_max[0]) : "—"; sub: root.d ? Wx.uvText(root.d.daily.uv_index_max[0]) : "" }
                        Tile { title: "Восход и закат"; icon: "weather_sunset_up"; big: root.d ? root.hhmm(root.d.daily.sunrise[0]) : "—"; sub: root.d ? "Закат: " + root.hhmm(root.d.daily.sunset[0]) : "" }
                        Tile { title: "Осадки"; icon: "water"; big: root.d ? (root.d.daily.precipitation_sum[0] || 0).toFixed(1).replace(".", ",") + " мм" : "—"; sub: root.d ? "Сегодня · вероятность " + root.d.daily.precipitation_probability_max[0] + "%" : "" }
                        Tile { title: "Давление"; icon: "gauge"; big: root.d ? Math.round(root.d.current.pressure_msl * 0.750062) + "" : "—"; sub: root.d ? "мм рт. ст. · видимость " + Math.round((root.d.current.visibility || 0) / 1000) + " км" : "" }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Данные: Open-Meteo.com (CC BY 4.0)" + (root.loading ? " · обновление…" : ""); color: "#99ffffff"; font.family: Theme.font; font.pixelSize: 10 }
                }
            }
            Keys.onPressed: e => { if (e.key === Qt.Key_F5 || (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_R)) { refreshAll(); e.accepted = true } }
            PopMenu { id: menu }
        }
    }
}
