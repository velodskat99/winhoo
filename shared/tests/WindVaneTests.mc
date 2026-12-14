import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

function distance(x as Number, y as Number, cx as Number, cy as Number) as Float {
    var dx = (x - cx).toFloat();
    var dy = (y - cy).toFloat();
    return Math.sqrt(dx * dx + dy * dy).toFloat();
}

//! The triangle sits where the wind comes FROM (0 = straight ahead, clockwise) and points at the rider.
(:test)
function trianglePointsTowardCentre(logger as Logger) as Boolean {
    var cx = 100;
    var cy = 100;
    var pts = WindVane.trianglePoints(cx, cy, 40, 0.0, 12);
    var tip = pts[0];
    Test.assertEqual(tip[0], cx);
    Test.assert(tip[1] < cy);
    Test.assert(pts[1][1] < tip[1]);
    Test.assert(pts[2][1] < tip[1]);

    pts = WindVane.trianglePoints(cx, cy, 40, 90.0, 12);
    Test.assertEqual(pts[0][1], cy);
    Test.assert(pts[0][0] > cx);

    pts = WindVane.trianglePoints(cx, cy, 40, 180.0, 12);
    Test.assert(pts[0][1] > cy);

    pts = WindVane.trianglePoints(cx, cy, 40, 225.0, 12);
    var baseX = (pts[1][0] + pts[2][0]) / 2;
    var baseY = (pts[1][1] + pts[2][1]) / 2;
    Test.assert(distance(pts[0][0], pts[0][1], cx, cy) < distance(baseX, baseY, cx, cy));
    return true;
}

(:test)
function vaneColoursByKind(logger as Logger) as Boolean {
    Test.assertEqual(WindVane.kindColor(WindMath.KIND_HEAD), 0xEF9F27);
    Test.assertEqual(WindVane.kindColor(WindMath.KIND_TAIL), 0x1D9E75);
    Test.assertEqual(WindVane.kindColor(WindMath.KIND_CROSS), 0x378ADD);
    Test.assert(WindVane.kindColor(WindMath.KIND_CALM) == null);
    return true;
}
