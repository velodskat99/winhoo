import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Wind vane shared by Zoom Page and Wind Streaks: a ring, a heading-up rider chevron in the middle,
//! and a solid triangle on the ring where the wind comes FROM, its tip pointing at the rider.
module WindVane {
    const COLOR_HEAD = 0xEF9F27;
    const COLOR_TAIL = 0x1D9E75;
    const COLOR_CROSS = 0x378ADD;

    //! Triangle colour for a WindMath kind; null for calm (no triangle).
    function kindColor(kind as Number) as Number or Null {
        if (kind == WindMath.KIND_HEAD) {
            return COLOR_HEAD;
        }
        if (kind == WindMath.KIND_TAIL) {
            return COLOR_TAIL;
        }
        if (kind == WindMath.KIND_CROSS) {
            return COLOR_CROSS;
        }
        return null;
    }

    //! relDeg: wind-from angle relative to travel (0 = straight ahead, clockwise).
    //! Point 0 is the tip, `size` inside the ring; the base straddles the ring.
    function trianglePoints(cx as Number, cy as Number, r as Number, relDeg as Float, size as Number) as Array<Graphics.Point2D> {
        var a = Math.toRadians(relDeg);
        var ux = Math.sin(a);
        var uy = -Math.cos(a);
        var tipR = r - size;
        var baseR = r + size * 0.35;
        var half = size * 0.6;
        var bx = cx + ux * baseR;
        var by = cy + uy * baseR;
        return [
            [px(cx + ux * tipR), px(cy + uy * tipR)],
            [px(bx - uy * half), px(by + ux * half)],
            [px(bx + uy * half), px(by - ux * half)]
        ];
    }

    function triangleSize(r as Number) as Number {
        var s = (r * 0.42).toNumber();
        return s < 4 ? 4 : s;
    }

    //! fg colours the ring and the rider. A null relDeg or triColor hides the triangle
    //! (no heading yet, calm wind, or no data).
    function draw(dc as Graphics.Dc, cx as Number, cy as Number, r as Number,
                  relDeg as Float or Null, triColor as Number or Null, fg as Number) as Void {
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 30 ? 3 : 2);
        dc.drawCircle(cx, cy, r);
        dc.setPenWidth(1);
        var s = r * 0.5;
        dc.fillPolygon([
            [cx, px(cy - s * 1.1)],
            [px(cx + s * 0.75), px(cy + s * 0.8)],
            [cx, px(cy + s * 0.35)],
            [px(cx - s * 0.75), px(cy + s * 0.8)]
        ]);
        if (relDeg != null && triColor != null) {
            dc.setColor(triColor, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(trianglePoints(cx, cy, r, relDeg, triangleSize(r)));
        }
    }

    //! Nearest pixel (screen coordinates are never far below zero).
    function px(v as Numeric) as Number {
        return (v + 0.5).toNumber();
    }
}
