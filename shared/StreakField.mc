import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Apple-Weather-style wind streaks. Each call to stepAndDraw (once per onUpdate, ~1 s)
//! moves every streak along the wind and redraws it as a three-segment dim-to-bright line.
//! No alpha blending is used, so it works on every Edge display.
class StreakField {
    private const MAX_STREAKS = 90;
    private const MARGIN = 60.0;

    private var _xs as Array<Float> = [] as Array<Float>;
    private var _ys as Array<Float> = [] as Array<Float>;
    private var _w as Number = 0;
    private var _h as Number = 0;

    function initialize() {
    }

    private function reseed(w as Number, h as Number) as Void {
        _w = w;
        _h = h;
        _xs = [] as Array<Float>;
        _ys = [] as Array<Float>;
        for (var i = 0; i < MAX_STREAKS; i++) {
            _xs.add((Math.rand() % w).toFloat());
            _ys.add((Math.rand() % h).toFloat());
        }
    }

    //! (vx, vy): unit vector of the streak motion on screen. colors: [tail, middle, head].
    function stepAndDraw(dc as Graphics.Dc, vx as Float, vy as Float, kmh as Float,
                         colors as Array<Number>, penWidth as Number) as Void {
        stepAndDrawIn(dc, [0, 0, dc.getWidth(), dc.getHeight()] as Array<Number>, vx, vy, kmh, colors, penWidth);
    }

    //! Same, inside box = [x, y, w, h]. Streaks run past the box edges, so clip the dc first when the
    //! box is smaller than the field. (An array keeps the argument list short.)
    function stepAndDrawIn(dc as Graphics.Dc, box as Array<Number>, vx as Float, vy as Float, kmh as Float,
                           colors as Array<Number>, penWidth as Number) as Void {
        var ox = box[0];
        var oy = box[1];
        var w = box[2];
        var h = box[3];
        if (w <= 0 || h <= 0 || kmh < WindMath.CALM_KMH) {
            return;
        }
        if (w != _w || h != _h) {
            reseed(w, h);
        }

        var count = (w * h / 2600.0 * (0.35 + kmh / 28.0)).toNumber();
        if (count > MAX_STREAKS) {
            count = MAX_STREAKS;
        }
        var len = 8.0 + 1.1 * kmh;
        var step = 6.0 + kmh;
        var spanX = w + 2 * MARGIN;
        var spanY = h + 2 * MARGIN;

        for (var i = 0; i < MAX_STREAKS; i++) {
            var x = _xs[i] + vx * step;
            var y = _ys[i] + vy * step;
            if (x < -MARGIN) {
                x += spanX;
            } else if (x > w + MARGIN) {
                x -= spanX;
            }
            if (y < -MARGIN) {
                y += spanY;
            } else if (y > h + MARGIN) {
                y -= spanY;
            }
            _xs[i] = x;
            _ys[i] = y;
        }

        dc.setPenWidth(penWidth);
        for (var j = 0; j < count; j++) {
            var hx = _xs[j] + ox;
            var hy = _ys[j] + oy;
            var tx = hx - vx * len;
            var ty = hy - vy * len;
            for (var s = 0; s < 3; s++) {
                var f0 = s / 3.0;
                var f1 = (s + 1) / 3.0;
                dc.setColor(colors[s], Graphics.COLOR_TRANSPARENT);
                dc.drawLine(
                    (tx + (hx - tx) * f0).toNumber(), (ty + (hy - ty) * f0).toNumber(),
                    (tx + (hx - tx) * f1).toNumber(), (ty + (hy - ty) * f1).toNumber()
                );
            }
        }
        dc.setPenWidth(1);
    }
}
