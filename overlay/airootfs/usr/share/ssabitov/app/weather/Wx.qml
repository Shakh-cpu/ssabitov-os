// Данные погоды (Open-Meteo, без ключа) и описания кодов погоды
pragma Singleton
import QtQuick

QtObject {
    readonly property string api: "https://api.open-meteo.com/v1/forecast"
    readonly property string geo: "https://geocoding-api.open-meteo.com/v1/search"
    readonly property string air: "https://air-quality-api.open-meteo.com/v1/air-quality"
    function get(url, cb) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            if (x.status === 200) { try { cb(JSON.parse(x.responseText), "") } catch (e) { cb(null, "Неверный ответ сервера") } }
            else cb(null, x.status === 0 ? "Нет подключения к интернету" : "Ошибка сервера " + x.status)
        }
        x.open("GET", url); x.send()
    }
    function forecast(lat, lon, cb) {
        get(api + "?latitude=" + lat + "&longitude=" + lon +
            "&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,wind_speed_10m,wind_direction_10m,wind_gusts_10m,pressure_msl,precipitation,cloud_cover,visibility" +
            "&hourly=temperature_2m,weather_code,precipitation_probability,is_day" +
            "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max,precipitation_sum" +
            "&timezone=auto&forecast_days=10&wind_speed_unit=ms", cb)
    }
    function airq(lat, lon, cb) { get(air + "?latitude=" + lat + "&longitude=" + lon + "&current=us_aqi,pm2_5,pm10&timezone=auto", cb) }
    function search(q, cb) { get(geo + "?name=" + encodeURIComponent(q) + "&count=10&language=ru&format=json", cb) }

    // код погоды WMO → [текст, значок день, значок ночь, тип фона]
    function info(code) {
        const m = {
            0: ["Ясно", "weather_sunny", "weather_night", "clear"],
            1: ["Преимущественно ясно", "weather_partly_cloudy", "weather_night_partly_cloudy", "clear"],
            2: ["Переменная облачность", "weather_partly_cloudy", "weather_night_partly_cloudy", "cloudy"],
            3: ["Пасмурно", "weather_cloudy", "weather_cloudy", "overcast"],
            45: ["Туман", "weather_fog", "weather_fog", "fog"], 48: ["Изморозь", "weather_fog", "weather_fog", "fog"],
            51: ["Лёгкая морось", "weather_rainy", "weather_rainy", "rain"], 53: ["Морось", "weather_rainy", "weather_rainy", "rain"], 55: ["Сильная морось", "weather_rainy", "weather_rainy", "rain"],
            56: ["Ледяная морось", "weather_snowy_rainy", "weather_snowy_rainy", "rain"], 57: ["Ледяная морось", "weather_snowy_rainy", "weather_snowy_rainy", "rain"],
            61: ["Небольшой дождь", "weather_rainy", "weather_rainy", "rain"], 63: ["Дождь", "weather_rainy", "weather_rainy", "rain"], 65: ["Ливень", "weather_pouring", "weather_pouring", "rain"],
            66: ["Ледяной дождь", "weather_snowy_rainy", "weather_snowy_rainy", "rain"], 67: ["Ледяной дождь", "weather_snowy_rainy", "weather_snowy_rainy", "rain"],
            71: ["Небольшой снег", "weather_snowy", "weather_snowy", "snow"], 73: ["Снег", "weather_snowy", "weather_snowy", "snow"], 75: ["Сильный снег", "weather_snowy", "weather_snowy", "snow"], 77: ["Снежные зёрна", "weather_snowy", "weather_snowy", "snow"],
            80: ["Ливневый дождь", "weather_pouring", "weather_pouring", "rain"], 81: ["Ливни", "weather_pouring", "weather_pouring", "rain"], 82: ["Сильные ливни", "weather_pouring", "weather_pouring", "rain"],
            85: ["Снегопад", "weather_snowy", "weather_snowy", "snow"], 86: ["Сильный снегопад", "weather_snowy", "weather_snowy", "snow"],
            95: ["Гроза", "weather_lightning", "weather_lightning", "storm"], 96: ["Гроза с градом", "weather_hail", "weather_hail", "storm"], 99: ["Гроза с градом", "weather_hail", "weather_hail", "storm"]
        }
        return m[code] || ["—", "weather_cloudy", "weather_cloudy", "cloudy"]
    }
    // фон в стиле macOS
    function sky(kind, day) {
        if (!day) return kind === "clear" ? ["#0b1026", "#1f2a5c"] : kind === "snow" ? ["#1c2333", "#3a4458"] : ["#111722", "#2b3444"]
        switch (kind) {
        case "clear": return ["#2f7fe6", "#7fb8f5"]
        case "cloudy": return ["#4a7bb7", "#9db8d6"]
        case "overcast": return ["#5c6b7d", "#9aa6b4"]
        case "fog": return ["#7d8791", "#b7bec6"]
        case "rain": return ["#3d4f66", "#6f8297"]
        case "snow": return ["#8aa4c2", "#d6e2ee"]
        case "storm": return ["#2b2f45", "#575c78"]
        }
        return ["#4a7bb7", "#9db8d6"]
    }
    readonly property var dirs: ["С", "СВ", "В", "ЮВ", "Ю", "ЮЗ", "З", "СЗ"]
    function windDir(d) { return dirs[Math.round(d / 45) % 8] }
    function aqiText(a) { return a <= 50 ? "Хорошо" : a <= 100 ? "Умеренно" : a <= 150 ? "Вредно для чувствительных" : a <= 200 ? "Вредно" : a <= 300 ? "Очень вредно" : "Опасно" }
    function aqiColor(a) { return a <= 50 ? "#30d158" : a <= 100 ? "#ffd60a" : a <= 150 ? "#ff9f0a" : a <= 200 ? "#ff453a" : a <= 300 ? "#bf5af2" : "#8e1b3a" }
    function uvText(u) { return u < 3 ? "Низкий" : u < 6 ? "Умеренный" : u < 8 ? "Высокий" : u < 11 ? "Очень высокий" : "Экстремальный" }

    // города Казахстана для быстрого добавления
    readonly property var kz: [
        ["Алматы", 43.2567, 76.9286], ["Астана", 51.1801, 71.4460], ["Шымкент", 42.3000, 69.6000], ["Жаркент", 44.1628, 80.0000],
        ["Караганда", 49.8047, 73.1094], ["Актобе", 50.2797, 57.2072], ["Тараз", 42.9000, 71.3667], ["Павлодар", 52.2873, 76.9674],
        ["Усть-Каменогорск", 49.9483, 82.6275], ["Семей", 50.4111, 80.2275], ["Атырау", 47.1167, 51.8833], ["Актау", 43.6500, 51.2000],
        ["Костанай", 53.2144, 63.6246], ["Кызылорда", 44.8528, 65.5092], ["Уральск", 51.2333, 51.3667], ["Петропавловск", 54.8667, 69.1500],
        ["Туркестан", 43.3000, 68.2500], ["Кокшетау", 53.2833, 69.4000], ["Талдыкорган", 45.0167, 78.3667], ["Конаев", 43.8667, 77.0667], ["Экибастуз", 51.7298, 75.3266]
    ]
}
