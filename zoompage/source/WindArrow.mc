import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! The wind cell's arrow (pure geometry, no drawing). It points where the wind blows to, heading up:
//! down for a headwind, up for a tailwind. A slim solid triangle for weak wind, a wide arrow with a
//! notch at the back from STRONG_KMH. Both are our own outlines in thousandths of the radius, tip
//! first, pointing up, and stay inside a circle of diameter s whichever way they turn.
module WindArrow {
    //! Beaufort 4 (moderate breeze) starts here.
    const STRONG_KMH = 20.0;
    //! Space kept between the arrow's box and the number.
    const GAP = 8;
    //! Drawn diameter as a percentage of the box size.
    const ARROW_PCT = 80;
    //! Below this drawn diameter the arrow is left out and only the number shows.
    const MIN_S = 10;
    const WEAK = [0, -1000, 566, 825, -566, 825] as Array<Number>;
    const STRONG = [0, -1000, 720, 694, 0, 101, -720, 694] as Array<Number>;

    function isStrong(spdKmh as Float) as Boolean {
        return spdKmh >= STRONG_KMH;
    }

    //! Where the wind blows to, from where it comes from.
    function flowDeg(fromDeg as Numeric) as Float {
        return WindMath.normDeg(fromDeg + 180);
    }

    function drawSize(s as Number) as Number {
        return s * ARROW_PCT / 100;
    }

    //! Corners of the arrow centred on (cx, cy) in a circle of diameter s, turned clockwise by deg.
    //! The tip points along (sin deg, -cos deg); with deg = rel + 180 that is WindMath.streakVector(rel).
    function points(cx as Number, cy as Number, s as Number, deg as Float, strong as Boolean) as Array<Array<Number>> {
        var outline = strong ? STRONG : WEAK;
        var a = Math.toRadians(deg);
        var cosA = Math.cos(a);
        var sinA = Math.sin(a);
        var k = s / 2.0 / 1000.0;
        var out = [] as Array<Array<Number>>;
        for (var i = 0; i < outline.size(); i += 2) {
            var x = outline[i];
            var y = outline[i + 1];
            var px = Math.round(cx + (x * cosA - y * sinA) * k).toNumber();
            var py = Math.round(cy + (x * sinA + y * cosA) * k).toNumber();
            out.add([px, py] as Array<Number>);
        }
        return out;
    }

    //! [cx, cy, s]: space below the label and left of a two-digit number (plus GAP), with its bottom
    //! level with the digits'. s is the smaller of the room's width and height.
    function box(x as Number, y as Number, cw as Number, labelH as Number, numBottom as Number,
                 digitH as Number) as Array<Number> {
        var margin = BigDigits.sideMargin(cw);
        var slot = BigDigits.width("88", digitH);
        var room = cw - 2 * margin - slot - GAP;
        var top = y + labelH;
        var iconH = numBottom - top;
        var s = room < iconH ? room : iconH;
        return [x + margin + room / 2, top + iconH / 2, s] as Array<Number>;
    }

    //! Cap height of the number next to the arrow: h, or smaller so it fits the two-digit slot.
    function numberHeight(text as String, h as Number) as Number {
        return BigDigits.fitTo(text, h, BigDigits.width("88", h));
    }

    //! Grey when stale; the text colour before there is a heading (north up); white on the blue
    //! streaks; else the head / tail / cross colour.
    function color(kind as Number, north as Boolean, blue as Boolean, stale as Boolean, fg as Number) as Number {
        if (stale) {
            return Graphics.COLOR_LT_GRAY;
        }
        if (north) {
            return fg;
        }
        if (blue) {
            return Graphics.COLOR_WHITE;
        }
        var c = WindVane.kindColor(kind);
        if (c == null) {
            return fg;
        }
        return c;
    }

    //! Left edge of the "N" (nW wide) above the arrow: centred on cx when that leaves 2 px before the
    //! label, else right-aligned 2 px left of the label; null when that would start left of cellX + 2.
    function nLeft(cx as Number, nW as Number, cellX as Number, labelLeft as Number) as Number or Null {
        var left = cx - nW / 2;
        if (left < cellX + 2) {
            left = cellX + 2;
        }
        if (left + nW + 2 <= labelLeft) {
            return left;
        }
        left = labelLeft - 2 - nW;
        return left >= cellX + 2 ? left : null;
    }
}
