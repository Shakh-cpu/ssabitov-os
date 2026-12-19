// График за последние 60 замеров
import QtQuick

Canvas {
    id: g
    property var values: []
    property var values2: []           // вторая линия (например, отдача по сети)
    property real maxV: 100
    property color lineColor: (Theme.light ? "#0a8f4a" : "#39ff88")
    property color line2Color: Theme.orange
    property bool active: true               // скрытый график ничего не рисует
    onActiveChanged: if (active) requestPaint()
    onValuesChanged: if (active) requestPaint()
    onWidthChanged: if (active) requestPaint()
    renderStrategy: Canvas.Cooperative
    function series(ctx, arr, col, fill) {
        if (arr.length < 2) return
        const n = 60, step = width / (n - 1), mv = Math.max(maxV, 1e-9)
        ctx.beginPath()
        const off = n - arr.length
        for (let i = 0; i < arr.length; i++) {
            const x = (off + i) * step, y = height - 2 - (height - 6) * Math.min(1, arr[i] / mv)
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.lineWidth = 2; ctx.strokeStyle = col; ctx.lineJoin = "round"; ctx.stroke()
        if (fill) {
            ctx.lineTo(width, height); ctx.lineTo(off * step, height); ctx.closePath()
            const gr = ctx.createLinearGradient(0, 0, 0, height)
            gr.addColorStop(0, Qt.rgba(col.r, col.g, col.b, 0.35)); gr.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.02))
            ctx.fillStyle = gr; ctx.fill()
        }
    }
    onPaint: {
        const ctx = getContext("2d"); ctx.reset()
        ctx.strokeStyle = Theme.sep; ctx.lineWidth = 1
        for (let i = 1; i < 4; i++) { ctx.beginPath(); ctx.moveTo(0, height * i / 4); ctx.lineTo(width, height * i / 4); ctx.stroke() }
        series(ctx, values, lineColor, true)
        series(ctx, values2, line2Color, false)
    }
}
