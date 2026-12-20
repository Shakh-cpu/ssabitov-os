// Ssabitov Store — фирменный стиль: чёрный + красный, шрифты Unbounded (заголовки) и Manrope (текст)
pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property color bg: "#09090b"
    readonly property color panel: "#0f0f12"
    readonly property color card: "#141418"
    readonly property color cardHi: "#1b1b21"
    readonly property color line: "#24242b"
    readonly property color lineHot: "#5a1820"
    readonly property color red: "#ff2d3a"
    readonly property color red2: "#d10f1d"
    readonly property color redDeep: "#5c0a12"
    readonly property color text: "#f5f5f7"
    readonly property color dim: "#a3a3ad"
    readonly property color faint: "#686873"
    readonly property color ok: "#32d583"
    readonly property string display: "Unbounded"
    readonly property string body: "Manrope"
    // лёгкий режим (слабый ПК): короче анимации
    readonly property bool lite: Quickshell.env("SSABITOV_LITE") === "1"
    readonly property int fast: lite ? 90 : 160
    readonly property int mid: lite ? 140 : 280
    readonly property int slow: lite ? 200 : 520
}
