// Разбор и вычисление выражений (без eval): + − × ÷ ^ % ! ( ) sin cos tan ln log √ π e
pragma Singleton
import QtQuick

QtObject {
    property bool deg: true
    function tokenize(s) {
        const t = []; let i = 0
        while (i < s.length) {
            const c = s[i]
            if (c === " ") { i++; continue }
            if (/[0-9,.]/.test(c)) { let j = i; while (j < s.length && /[0-9,.]/.test(s[j])) j++; t.push({ k: "n", v: parseFloat(s.substring(i, j).replace(",", ".")) }); i = j; continue }
            if (/[a-zа-я√]/i.test(c)) {
                const m = s.substring(i).match(/^(sin|cos|tan|asin|acos|atan|ln|log|√|π|e)/)
                if (!m) throw "?"
                const w = m[1]; i += w.length
                if (w === "π") t.push({ k: "n", v: Math.PI }); else if (w === "e") t.push({ k: "n", v: Math.E }); else t.push({ k: "f", v: w })
                continue
            }
            t.push({ k: "o", v: c }); i++
        }
        return t
    }
    function evaluate(s) {
        const t = tokenize(s); let p = 0
        const peek = () => t[p], eat = v => { if (t[p] && t[p].v === v) { p++; return true } return false }
        function expr() { let v = term(); for (;;) { if (eat("+")) v += term(); else if (eat("−") || eat("-")) v -= term(); else return v } }
        function term() {
            let v = factor()
            for (;;) {
                if (eat("×") || eat("*")) v *= factor()
                else if (eat("÷") || eat("/")) { const d = factor(); if (d === 0) throw "div0"; v /= d }
                else if (peek() && (peek().k === "n" || peek().k === "f" || peek().v === "(")) v *= factor()   // 2π, 3(4)
                else return v
            }
        }
        function factor() { const b = unary(); if (eat("^")) return Math.pow(b, factor()); return b }
        function unary() { if (eat("−") || eat("-")) return -unary(); if (eat("+")) return unary(); return postfix() }
        function postfix() {
            let v = primary()
            for (;;) {
                if (eat("!")) { if (v < 0 || v > 170 || v !== Math.floor(v)) throw "fact"; let r = 1; for (let k = 2; k <= v; k++) r *= k; v = r }
                else if (eat("%")) v /= 100
                else return v
            }
        }
        function primary() {
            const x = t[p]
            if (!x) throw "end"
            if (x.k === "n") { p++; return x.v }
            if (x.k === "f") {
                p++
                const a = eat("(") ? (function () { const r = expr(); eat(")"); return r })() : unary()
                const r = deg ? Math.PI / 180 : 1
                switch (x.v) {
                case "sin": return Math.sin(a * r)
                case "cos": return Math.cos(a * r)
                case "tan": return Math.tan(a * r)
                case "asin": return Math.asin(a) / r
                case "acos": return Math.acos(a) / r
                case "atan": return Math.atan(a) / r
                case "ln": if (a <= 0) throw "dom"; return Math.log(a)
                case "log": if (a <= 0) throw "dom"; return Math.log10(a)
                case "√": if (a < 0) throw "dom"; return Math.sqrt(a)
                }
            }
            if (eat("(")) { const v = expr(); eat(")"); return v }
            throw "syntax"
        }
        const v = expr()
        if (p < t.length) throw "syntax"
        if (!isFinite(v)) throw "inf"
        return v
    }
    // красивый вывод: 12 345,678 · без ошибок плавающей точки
    function fmt(v) {
        if (Math.abs(v) < 1e-12) v = 0
        if (Math.abs(v) >= 1e15 || (Math.abs(v) < 1e-7 && v !== 0)) return v.toExponential(8).replace(/\.?0+e/, "e").replace(".", ",")
        let s = String(parseFloat(v.toPrecision(14)))
        const neg = s[0] === "-"; if (neg) s = s.substring(1)
        let [ip, fp] = s.split(".")
        ip = ip.replace(/\B(?=(\d{3})+(?!\d))/g, " ")
        return (neg ? "−" : "") + ip + (fp ? "," + fp : "")
    }
}
