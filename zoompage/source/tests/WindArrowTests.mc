import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

//! The wind cell's arrow: outlines and rotation, its box, the number next to it, colours and the "N".

(:test)
function windArrowWeakPoints(logger as Logger) as Boolean {
    // A 60 px box gives a 24 px drawn radius. Tip first, pointing up, then right.
    var exp = [[100, 76, 114, 120, 86, 120], [124, 100, 80, 114, 80, 86]] as Array<Array<Number>>;
    var deg = [0.0, 90.0] as Array<Float>;
    var s = WindArrow.drawSize(60);
    for (var k = 0; k < 2; k++) {
        var p = WindArrow.points(100, 100, s, deg[k], false);
        Test.assertEqual(p.size(), 3);
        for (var i = 0; i < 3; i++) {
            Test.assertEqual(p[i][0], exp[k][2 * i]);
            Test.assertEqual(p[i][1], exp[k][2 * i + 1]);
        }
    }
    return true;
}

(:test)
function windArrowStrongPoints(logger as Logger) as Boolean {
    // A 60 px box gives a 24 px drawn radius. For a headwind the tip points down.
    var exp = [100, 124, 83, 83, 100, 98, 117, 83] as Array<Number>;
    var p = WindArrow.points(100, 100, WindArrow.drawSize(60), 180.0, true);
    Test.assertEqual(p.size(), 4);
    for (var i = 0; i < 4; i++) {
        Test.assertEqual(p[i][0], exp[2 * i]);
        Test.assertEqual(p[i][1], exp[2 * i + 1]);
    }
    return true;
}

(:test)
function windArrowStaysInCircle(logger as Logger) as Boolean {
    // Any direction, either shape: every corner within r + 1 px of the centre (r = 24).
    var s = WindArrow.drawSize(60);
    for (var a = 0; a < 360; a += 15) {
        for (var k = 0; k < 2; k++) {
            var p = WindArrow.points(100, 100, s, a.toFloat(), k == 1);
            for (var i = 0; i < p.size(); i++) {
                var dx = p[i][0] - 100;
                var dy = p[i][1] - 100;
                Test.assert(dx * dx + dy * dy <= 25 * 25);
            }
        }
    }
    return true;
}

(:test)
function windArrowFlowAndStrength(logger as Logger) as Boolean {
    // Wind from 30 degrees (ahead, a little right) blows towards 210.
    Test.assertEqual(WindArrow.flowDeg(30.0).toNumber(), 210);
    Test.assertEqual(WindArrow.flowDeg(270).toNumber(), 90);
    Test.assertEqual(WindArrow.flowDeg(180.0).toNumber(), 0);
    Test.assertEqual(WindArrow.flowDeg(359.0).toNumber(), 179);
    Test.assert(!WindArrow.isStrong(19.9));
    Test.assert(WindArrow.isStrong(20.0));
    return true;
}

(:test)
function windArrowBox(logger as Logger) as Boolean {
    // Edge 1040, 9-cell page, right cell of the first row: digits 42 px, digit bottom at 211.
    var b = WindArrow.box(141, 130, 141, 36, 211, 42);
    Test.assertEqual(b[0], 179);
    Test.assertEqual(b[1], 188);
    Test.assertEqual(b[2], 45);
    // 7-cell page: 129 px minus the 70 px number slot and 8 px gap.
    var digits = ZoomLayout.halfDigitHeight(282, 104, 36);
    var seven = WindArrow.box(141, 158, 141, 36, 258, digits);
    Test.assertEqual(seven[2], 51);
    Test.assertEqual(WindArrow.drawSize(seven[2]), 40);
    Test.assertEqual(WindArrow.nLeft(seven[0], 8, 141, 200), 168);
    Test.assertEqual(WindArrow.nLeft(seven[0], 8, 141, 176), 166);
    Test.assert(WindArrow.nLeft(seven[0], 8, 141, 150) == null);
    return true;
}

(:test)
function windFullRowClearance(logger as Logger) as Boolean {
    // 130 px row, 36 px title block and an 18 px XTINY extra line with 4 px spacing.
    var area = 130 - 22;
    var bottom = area - ZoomLayout.bottomPad(130);
    var digits = ZoomLayout.cellDigitHeight(true, 282, bottom - 36, 41);
    Test.assertEqual(digits, 63);
    Test.assert(36 + digits + 5 + 22 <= 130);
    var box = WindArrow.box(0, 0, 282, 36, bottom, digits);
    Test.assert(box[1] - box[2] / 2 >= 36);
    Test.assert(box[1] + box[2] / 2 <= bottom);
    return true;
}

(:test)
function windArrowDrawSize80(logger as Logger) as Boolean {
    Test.assertEqual(WindArrow.drawSize(45), 36);
    Test.assertEqual(WindArrow.drawSize(64), 51);
    Test.assertEqual(WindArrow.drawSize(66), 52);
    Test.assertEqual(WindArrow.drawSize(48), 38);
    return true;
}

(:test)
function windArrowBoxTooSmall(logger as Logger) as Boolean {
    // A 50 px cell leaves a 3 px box, so the cell shows only the number.
    Test.assert(WindArrow.drawSize(WindArrow.box(0, 0, 50, 20, 30, 20)[2]) < WindArrow.MIN_S);
    // A box of 12 px draws at 9 px. A box of 13 px reaches the 10 px minimum.
    Test.assertEqual(WindArrow.drawSize(12), WindArrow.MIN_S - 1);
    Test.assertEqual(WindArrow.drawSize(13), WindArrow.MIN_S);
    return true;
}

(:test)
function windArrowNumberHeight(logger as Logger) as Boolean {
    // One or two digits keep the cell's height; three shrink into the two-digit slot.
    Test.assertEqual(WindArrow.numberHeight("9", 41), 41);
    Test.assertEqual(WindArrow.numberHeight("26", 41), 41);
    var h = WindArrow.numberHeight("123", 41);
    Test.assert(h < 41);
    Test.assert(BigDigits.width("123", h) <= BigDigits.width("88", 41));
    return true;
}

(:test)
function windArrowColors(logger as Logger) as Boolean {
    Test.assertEqual(WindArrow.color(WindMath.KIND_HEAD, false, false, false, 0xFFFFFF), 0xEF9F27);
    Test.assertEqual(WindArrow.color(WindMath.KIND_TAIL, false, false, false, 0xFFFFFF), 0x1D9E75);
    Test.assertEqual(WindArrow.color(WindMath.KIND_CROSS, false, false, false, 0xFFFFFF), 0x378ADD);
    Test.assertEqual(WindArrow.color(WindMath.KIND_HEAD, false, false, true, 0xFFFFFF), Graphics.COLOR_LT_GRAY);
    Test.assertEqual(WindArrow.color(WindMath.KIND_HEAD, false, true, false, 0xFFFFFF), Graphics.COLOR_WHITE);
    Test.assertEqual(WindArrow.color(WindMath.KIND_HEAD, true, false, false, 0x000000), 0x000000);
    return true;
}

(:test)
function windArrowNPlacement(logger as Logger) as Boolean {
    // Centred over the arrow when it clears the label by 2 px...
    Test.assertEqual(WindArrow.nLeft(180, 8, 141, 200), 176);
    // ...else right-aligned 2 px left of the label...
    Test.assertEqual(WindArrow.nLeft(180, 8, 141, 184), 174);
    // ...and left out when that would leave the cell.
    Test.assert(WindArrow.nLeft(150, 8, 141, 150) == null);
    return true;
}
