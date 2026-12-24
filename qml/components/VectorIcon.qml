import QtQuick 2.15
import CuteTheme 1.0

/*
 * VectorIcon.qml
 * --------------
 * Hand-drawn Canvas icon set in the Cutefish "thin outline" style. Everything
 * is authored on a 24x24 grid and stroked at a constant optical weight, so the
 * glyphs stay crisp at any size and recolour instantly with the theme - no SVG
 * files, no raster assets, no scaling artefacts.
 */
Canvas {
    id: root

    property string name: ""
    property color  color: "#FFFFFF"
    property real   strokeWidth: 1.6
    property bool   filled: false

    width: 18
    height: 18
    antialiasing: true
    renderStrategy: Canvas.Cooperative

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onFilledChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // ---- path helpers -----------------------------------------------------
    function rr(c, x, y, w, h, r) {
        r = Math.min(r, w / 2, h / 2)
        c.beginPath()
        c.moveTo(x + r, y)
        c.lineTo(x + w - r, y);      c.arcTo(x + w, y, x + w, y + r, r)
        c.lineTo(x + w, y + h - r);  c.arcTo(x + w, y + h, x + w - r, y + h, r)
        c.lineTo(x + r, y + h);      c.arcTo(x, y + h, x, y + h - r, r)
        c.lineTo(x, y + r);          c.arcTo(x, y, x + r, y, r)
        c.closePath()
    }
    function ln(c, x1, y1, x2, y2) {
        c.beginPath(); c.moveTo(x1, y1); c.lineTo(x2, y2); c.stroke()
    }
    function cir(c, cx, cy, r) {
        c.beginPath(); c.arc(cx, cy, r, 0, Math.PI * 2); c.closePath()
    }

    onPaint: {
        var c = getContext("2d")
        c.reset()
        c.clearRect(0, 0, width, height)
        if (name === "")
            return

        var s = Math.min(width, height) / 24
        c.save()
        c.scale(s, s)
        c.strokeStyle = color
        c.fillStyle = color
        c.lineWidth = strokeWidth
        c.lineCap = "round"
        c.lineJoin = "round"

        switch (name) {

        // ---------------- window controls ----------------
        case "close":
            ln(c, 6.6, 6.6, 17.4, 17.4)
            ln(c, 17.4, 6.6, 6.6, 17.4)
            break

        case "minimize":
            ln(c, 6.5, 12, 17.5, 12)
            break

        case "maximize":
            // expand-corners glyph (⛶)
            c.beginPath()
            c.moveTo(14.5, 5.5); c.lineTo(18.5, 5.5); c.lineTo(18.5, 9.5)
            c.moveTo(18.5, 14.5); c.lineTo(18.5, 18.5); c.lineTo(14.5, 18.5)
            c.moveTo(9.5, 18.5); c.lineTo(5.5, 18.5); c.lineTo(5.5, 14.5)
            c.moveTo(5.5, 9.5); c.lineTo(5.5, 5.5); c.lineTo(9.5, 5.5)
            c.stroke()
            break

        case "restore":
            rr(c, 5.5, 8.5, 10, 10, 2.2); c.stroke()
            c.beginPath()
            c.moveTo(8.5, 5.5); c.lineTo(18.5, 5.5); c.lineTo(18.5, 15.5)
            c.stroke()
            break

        // ---------------- capture modes ------------------
        case "photo":
            rr(c, 2.8, 6.6, 18.4, 12.8, 3.0); c.stroke()
            c.beginPath()
            c.moveTo(8.6, 6.6); c.lineTo(9.8, 4.6); c.lineTo(14.2, 4.6); c.lineTo(15.4, 6.6)
            c.stroke()
            cir(c, 12, 13.0, 3.5); c.stroke()
            break

        case "video":
            rr(c, 2.6, 6.8, 12.6, 10.4, 2.6); c.stroke()
            c.beginPath()
            c.moveTo(15.2, 10.4); c.lineTo(20.6, 7.2); c.lineTo(20.6, 16.8); c.lineTo(15.2, 13.6)
            c.closePath(); c.stroke()
            break

        case "portrait":
            rr(c, 4.2, 3.6, 15.6, 16.8, 2.8); c.stroke()
            cir(c, 12, 10.0, 2.5); c.stroke()
            c.beginPath()
            c.moveTo(7.6, 17.2)
            c.quadraticCurveTo(7.6, 13.6, 12, 13.6)
            c.quadraticCurveTo(16.4, 13.6, 16.4, 17.2)
            c.stroke()
            break

        case "panorama":
            c.beginPath()
            c.moveTo(3.0, 8.2)
            c.quadraticCurveTo(12, 5.2, 21, 8.2)
            c.lineTo(21, 16.2)
            c.quadraticCurveTo(12, 19.2, 3.0, 16.2)
            c.closePath(); c.stroke()
            c.beginPath()
            c.moveTo(7.4, 14.2); c.lineTo(10.2, 11.0); c.lineTo(13.0, 14.2)
            c.moveTo(12.4, 13.4); c.lineTo(14.8, 11.2); c.lineTo(17.4, 14.0)
            c.stroke()
            break

        // ---------------- library ------------------------
        case "gallery":
            rr(c, 6.4, 4.2, 13.4, 11.4, 2.4)
            c.stroke()
            c.beginPath()
            c.moveTo(4.4, 7.4)
            c.lineTo(4.4, 17.8)
            c.arcTo(4.4, 19.8, 6.4, 19.8, 2.2)
            c.lineTo(15.6, 19.8)
            c.arcTo(17.6, 19.8, 17.6, 17.8, 2.2)
            c.lineTo(17.6, 17.2)
            c.stroke()
            cir(c, 10.4, 8.4, 1.25); c.stroke()
            c.beginPath()
            c.moveTo(6.9, 15.4); c.lineTo(10.0, 11.8); c.lineTo(12.8, 14.8)
            c.lineTo(14.6, 13.0); c.lineTo(16.6, 15.2)
            c.stroke()
            break

        case "heart":
            heartPath(c)
            if (filled) c.fill(); else c.stroke()
            break

        case "trash":
            c.beginPath()
            c.moveTo(4.6, 7.2); c.lineTo(19.4, 7.2)
            c.stroke()
            c.beginPath()
            c.moveTo(9.2, 7.2); c.lineTo(9.2, 5.0); c.lineTo(14.8, 5.0); c.lineTo(14.8, 7.2)
            c.stroke()
            c.beginPath()
            c.moveTo(6.5, 7.2); c.lineTo(7.5, 19.4)
            c.arcTo(7.6, 20.2, 8.4, 20.2, 0.9)
            c.lineTo(15.6, 20.2)
            c.arcTo(16.4, 20.2, 16.5, 19.4, 0.9)
            c.lineTo(17.5, 7.2)
            c.stroke()
            ln(c, 10.4, 10.4, 10.7, 17.2)
            ln(c, 13.6, 10.4, 13.3, 17.2)
            break

        // ---------------- toolbar ------------------------
        case "chevronDown":
            c.beginPath()
            c.moveTo(7.2, 10.0); c.lineTo(12, 14.6); c.lineTo(16.8, 10.0)
            c.stroke()
            break

        case "chevronUp":
            c.beginPath()
            c.moveTo(7.2, 14.0); c.lineTo(12, 9.4); c.lineTo(16.8, 14.0)
            c.stroke()
            break

        case "chevronRight":
            c.beginPath()
            c.moveTo(9.6, 6.4); c.lineTo(15.0, 12.0); c.lineTo(9.6, 17.6)
            c.stroke()
            break

        case "grid":
            // 2x2 grid of square cells with a clear cross gap
            rr(c, 4.2, 4.2, 7.0, 7.0, 1.1); c.stroke()
            rr(c, 12.8, 4.2, 7.0, 7.0, 1.1); c.stroke()
            rr(c, 4.2, 12.8, 7.0, 7.0, 1.1); c.stroke()
            rr(c, 12.8, 12.8, 7.0, 7.0, 1.1); c.stroke()
            break

        case "timer":
            // stopwatch dial with the hand running out through the 1 o'clock edge
            cir(c, 11.6, 13.2, 7.6); c.stroke()
            ln(c, 11.6, 13.2, 18.2, 6.6)
            break

        case "mirror":
            // flip-horizontal: axis plus two solid wings
            ln(c, 12, 3.4, 12, 20.6)
            c.beginPath()
            c.moveTo(9.8, 6.2); c.lineTo(3.2, 18.4); c.lineTo(9.8, 18.4)
            c.closePath(); c.fill()
            c.beginPath()
            c.moveTo(14.2, 6.2); c.lineTo(20.8, 18.4); c.lineTo(14.2, 18.4)
            c.closePath(); c.fill()
            break

        case "settings":
            gear(c)
            break

        case "filter":
            cir(c, 9.2, 9.6, 4.6); c.stroke()
            cir(c, 14.8, 9.6, 4.6); c.stroke()
            cir(c, 12.0, 14.6, 4.6); c.stroke()
            break

        case "zoom":
            c.beginPath()
            c.arc(10.6, 10.6, 6.2, 0, Math.PI * 2)
            c.stroke()
            ln(c, 15.2, 15.2, 20.0, 20.0)
            ln(c, 8.0, 10.6, 13.2, 10.6)
            ln(c, 10.6, 8.0, 10.6, 13.2)
            break

        case "flash":
            c.beginPath()
            c.moveTo(13.4, 2.8); c.lineTo(6.2, 13.4); c.lineTo(11.4, 13.4)
            c.lineTo(10.6, 21.2); c.lineTo(17.8, 10.4); c.lineTo(12.6, 10.4)
            c.closePath(); c.stroke()
            break

        // ---------------- media actions ------------------
        case "play":
            c.beginPath()
            c.moveTo(8.6, 5.8); c.lineTo(18.4, 12.0); c.lineTo(8.6, 18.2)
            c.closePath()
            c.fill()
            break

        case "expand":
            c.beginPath()
            c.moveTo(14.0, 4.6); c.lineTo(19.4, 4.6); c.lineTo(19.4, 10.0)
            c.moveTo(19.4, 4.6); c.lineTo(13.0, 11.0)
            c.moveTo(10.0, 19.4); c.lineTo(4.6, 19.4); c.lineTo(4.6, 14.0)
            c.moveTo(4.6, 19.4); c.lineTo(11.0, 13.0)
            c.stroke()
            break

        case "restoreArrow":
            c.beginPath()
            c.arc(12, 12, 7.4, Math.PI * 0.42, Math.PI * 1.92)
            c.stroke()
            c.beginPath()
            c.moveTo(5.0, 8.4); c.lineTo(4.4, 13.6); c.lineTo(9.4, 12.6)
            c.stroke()
            break

        case "check":
            c.beginPath()
            c.moveTo(5.2, 12.6); c.lineTo(9.8, 17.2); c.lineTo(18.8, 7.0)
            c.stroke()
            break

        case "folder":
            c.beginPath()
            c.moveTo(3.4, 7.4)
            c.arcTo(3.4, 5.4, 5.4, 5.4, 1.6)
            c.lineTo(9.4, 5.4); c.lineTo(11.4, 7.8); c.lineTo(18.6, 7.8)
            c.arcTo(20.6, 7.8, 20.6, 9.8, 1.6)
            c.lineTo(20.6, 17.4)
            c.arcTo(20.6, 19.4, 18.6, 19.4, 1.6)
            c.lineTo(5.4, 19.4)
            c.arcTo(3.4, 19.4, 3.4, 17.4, 1.6)
            c.closePath(); c.stroke()
            break

        case "info":
            cir(c, 12, 12, 8.2); c.stroke()
            ln(c, 12, 11.0, 12, 16.4)
            cir(c, 12, 7.9, 0.9); c.fill()
            break

        case "sun":
            cir(c, 12, 12, 4.2); c.stroke()
            for (var i = 0; i < 8; ++i) {
                var a = i * Math.PI / 4
                ln(c, 12 + Math.cos(a) * 6.6, 12 + Math.sin(a) * 6.6,
                       12 + Math.cos(a) * 9.2, 12 + Math.sin(a) * 9.2)
            }
            break

        case "moon":
            c.beginPath()
            c.arc(12, 12, 8.0, Math.PI * 0.34, Math.PI * 1.66)
            c.arc(15.6, 8.4, 6.4, Math.PI * 1.60, Math.PI * 0.42, true)
            c.closePath(); c.stroke()
            break

        case "auto":
            c.beginPath()
            c.arc(12, 12, 7.6, Math.PI * 0.15, Math.PI * 1.85)
            c.stroke()
            ln(c, 9.4, 12.0, 11.4, 8.4)
            ln(c, 11.4, 8.4, 13.4, 12.0)
            ln(c, 9.9, 10.9, 12.9, 10.9)
            break

        case "speaker":
            c.beginPath()
            c.moveTo(4.6, 9.6); c.lineTo(8.4, 9.6); c.lineTo(12.6, 5.8)
            c.lineTo(12.6, 18.2); c.lineTo(8.4, 14.4); c.lineTo(4.6, 14.4)
            c.closePath(); c.stroke()
            c.beginPath()
            c.arc(14.6, 12, 3.4, -Math.PI * 0.36, Math.PI * 0.36)
            c.stroke()
            break

        case "speakerOff":
            c.beginPath()
            c.moveTo(4.6, 9.6); c.lineTo(8.4, 9.6); c.lineTo(12.6, 5.8)
            c.lineTo(12.6, 18.2); c.lineTo(8.4, 14.4); c.lineTo(4.6, 14.4)
            c.closePath(); c.stroke()
            ln(c, 15.4, 9.4, 20.0, 14.6)
            ln(c, 20.0, 9.4, 15.4, 14.6)
            break

        case "dot":
            cir(c, 12, 12, 4.0); c.fill()
            break

        default:
            cir(c, 12, 12, 7.0); c.stroke()
            break
        }

        c.restore()
    }

    function heartPath(c) {
        c.beginPath()
        c.moveTo(12, 19.6)
        c.bezierCurveTo(4.6, 14.6, 3.2, 10.6, 5.4, 7.9)
        c.bezierCurveTo(7.4, 5.5, 10.8, 6.2, 12, 8.5)
        c.bezierCurveTo(13.2, 6.2, 16.6, 5.5, 18.6, 7.9)
        c.bezierCurveTo(20.8, 10.6, 19.4, 14.6, 12, 19.6)
        c.closePath()
    }

    function gear(c) {
        // cog with flat-topped rectangular teeth rather than a star polygon
        var teeth = 8
        var outer = 9.0
        var inner = 6.6
        var step = Math.PI * 2 / teeth
        c.beginPath()
        for (var i = 0; i < teeth; ++i) {
            var b = i * step - Math.PI / 2
            var pts = [
                [b - step * 0.22, outer], [b + step * 0.22, outer],
                [b + step * 0.78, inner], [b + step * 1.22, inner]
            ]
            for (var k = 0; k < pts.length; ++k) {
                var x = 12 + Math.cos(pts[k][0]) * pts[k][1]
                var y = 12 + Math.sin(pts[k][0]) * pts[k][1]
                if (i === 0 && k === 0) c.moveTo(x, y); else c.lineTo(x, y)
            }
        }
        c.closePath()
        c.stroke()
        cir(c, 12, 12, 3.1)
        c.stroke()
    }
}
