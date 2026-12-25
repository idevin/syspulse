import QtQuick

// Sparkline.qml - small history chart used in the popup cards and the sparkline style.
// Minimal live sparkline (area + line), 0..100 scale.
Canvas {
    id: sp
    // Samples (0..100), oldest first; the newest sample is drawn at the right edge.
    property var values: []
    // Line colour; the area below the line is filled with a fading gradient of it.
    property color lineColor: "#38bdf8"
    // Number of samples the full width corresponds to.
    property int capacity: 30
    antialiasing: true
    onValuesChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    // Draw grid lines, the gradient area, the line and a dot on the latest sample.
    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var n = values.length
        // grid lines
        ctx.strokeStyle = "rgba(255,255,255,0.06)"
        ctx.lineWidth = 1
        for (var k = 1; k < 4; k++) {
            var gy = Math.round(height * k / 4) + 0.5
            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke()
        }
        if (n < 2) return
        var step = width / (capacity - 1)
        var x0 = width - (n - 1) * step
        /** Map a 0..100 value to a y coordinate, leaving a 2 px margin. */
        function yOf(v) { return height - 2 - (Math.max(0, Math.min(100, v)) / 100) * (height - 4) }
        var grad = ctx.createLinearGradient(0, 0, 0, height)
        var c = Qt.color(lineColor)
        grad.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.38))
        grad.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.0))
        ctx.beginPath()
        ctx.moveTo(x0, height)
        for (var i = 0; i < n; i++) ctx.lineTo(x0 + i * step, yOf(values[i]))
        ctx.lineTo(x0 + (n - 1) * step, height)
        ctx.closePath()
        ctx.fillStyle = grad
        ctx.fill()
        ctx.beginPath()
        for (var j = 0; j < n; j++) {
            var x = x0 + j * step, y = yOf(values[j])
            if (j === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.strokeStyle = lineColor
        ctx.lineWidth = 1.6
        ctx.lineJoin = "round"
        ctx.stroke()
        var lx = x0 + (n - 1) * step, ly = yOf(values[n - 1])
        ctx.beginPath(); ctx.arc(lx - 1, ly, 2.2, 0, Math.PI * 2)
        ctx.fillStyle = lineColor; ctx.fill()
    }
}
