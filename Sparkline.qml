import QtQuick

// A small 0..100 line chart with a soft gradient fill and a dot on the latest
// sample. Used inside the Vitals popup, one per metric.
Item {
  id: root

  property var values: []
  property color lineColor: "#cacccc"
  property color fillColor: "#cacccc"
  property real strokeWidth: 1.5
  property real topInset: 3
  property real bottomInset: 2
  property bool mirror: LayoutMirroring.enabled

  onValuesChanged: canvas.requestPaint()
  onLineColorChanged: canvas.requestPaint()
  onFillColorChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()
  onMirrorChanged: canvas.requestPaint()
  onVisibleChanged: if (visible) canvas.requestPaint()

  function rgba(color, alpha) {
    return "rgba(" +
      Math.round(color.r * 255) + "," +
      Math.round(color.g * 255) + "," +
      Math.round(color.b * 255) + "," +
      alpha + ")"
  }

  function tracePath(ctx, points) {
    if (points.length === 0) return
    ctx.moveTo(points[0].x, points[0].y)
    if (points.length === 1) {
      ctx.lineTo(points[0].x, points[0].y)
      return
    }
    if (points.length === 2) {
      ctx.lineTo(points[1].x, points[1].y)
      return
    }
    for (var i = 1; i < points.length - 1; i++) {
      var xc = (points[i].x + points[i + 1].x) / 2
      var yc = (points[i].y + points[i + 1].y) / 2
      ctx.quadraticCurveTo(points[i].x, points[i].y, xc, yc)
    }
    ctx.lineTo(points[points.length - 1].x, points[points.length - 1].y)
  }

  function paint(ctx) {
    var w = width
    var h = height
    ctx.clearRect(0, 0, w, h)
    if (w <= 0 || h <= 0) return

    // Hairline baseline.
    ctx.strokeStyle = rgba(root.lineColor, 0.12)
    ctx.lineWidth = 1
    ctx.beginPath()
    ctx.moveTo(0, h - 0.5)
    ctx.lineTo(w, h - 0.5)
    ctx.stroke()

    var vals = root.values || []
    if (vals.length === 0) return

    var points = []
    var top = root.topInset
    var usable = Math.max(1, h - root.topInset - root.bottomInset)
    for (var i = 0; i < vals.length; i++) {
      var v = Number(vals[i])
      if (!isFinite(v)) v = 0
      v = Math.max(0, Math.min(100, v))
      var x = vals.length === 1 ? w / 2 : (i / (vals.length - 1)) * w
      if (root.mirror) x = w - x
      var y = top + (1 - v / 100) * usable
      points.push({ x: x, y: y })
    }

    // Soft area under the line.
    ctx.beginPath()
    tracePath(ctx, points)
    ctx.lineTo(points[points.length - 1].x, h)
    ctx.lineTo(points[0].x, h)
    ctx.closePath()
    var gradient = ctx.createLinearGradient(0, top, 0, h)
    gradient.addColorStop(0, rgba(root.fillColor, 0.26))
    gradient.addColorStop(1, rgba(root.fillColor, 0.0))
    ctx.fillStyle = gradient
    ctx.fill()

    // The line itself.
    ctx.beginPath()
    tracePath(ctx, points)
    ctx.strokeStyle = rgba(root.lineColor, 0.95)
    ctx.lineWidth = root.strokeWidth
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.stroke()

    // Current sample dot.
    var last = points[points.length - 1]
    var dotX = Math.max(1.5, Math.min(w - 1.5, last.x))
    ctx.beginPath()
    ctx.arc(dotX, last.y, 1.8, 0, Math.PI * 2)
    ctx.fillStyle = rgba(root.lineColor, 1)
    ctx.fill()
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    antialiasing: true
    onPaint: root.paint(getContext("2d"))
  }
}
