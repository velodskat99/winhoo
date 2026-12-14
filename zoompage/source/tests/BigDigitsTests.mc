import Toybox.Lang;
import Toybox.Test;

//! Dc.fillPolygon takes at most 64 points; every generated contour must fit and be a real polygon.
(:test)
function glyphContoursFitPolygonLimit(logger as Logger) as Boolean {
    var sets = [DigitGlyphs.OUTER, DigitGlyphs.HOLES];
    for (var s = 0; s < sets.size(); s++) {
        var glyphs = sets[s] as Array<Array<ByteArray>>;
        for (var g = 0; g < glyphs.size(); g++) {
            var contours = glyphs[g];
            for (var c = 0; c < contours.size(); c++) {
                var n = contours[c].size();
                Test.assertEqual(n % 2, 0);
                Test.assert(n / 2 >= 3);
                Test.assert(n / 2 <= 64);
            }
        }
    }
    return true;
}

(:test)
function allGlyphsPresent(logger as Logger) as Boolean {
    var chars = "0123456789.:-/na%".toCharArray();
    Test.assertEqual(DigitGlyphs.OUTER.size(), 17);
    Test.assertEqual(DigitGlyphs.HOLES.size(), 17);
    Test.assertEqual(DigitGlyphs.ADVANCE.size(), 17);
    for (var i = 0; i < chars.size(); i++) {
        Test.assertEqual(BigDigits.glyphIndex(chars[i]), i);
        Test.assert(DigitGlyphs.OUTER[i].size() >= 1);
    }
    Test.assertEqual(BigDigits.glyphIndex('b'), -1);
    Test.assertEqual(DigitGlyphs.HOLES[15].size(), 1);   // 'a': one counter
    Test.assertEqual(DigitGlyphs.HOLES[16].size(), 2);   // '%': two
    Test.assert(BigDigits.supports("n/a"));
    Test.assert(BigDigits.supports("52/13"));
    Test.assert(BigDigits.supports("1:02:05"));
    Test.assert(!BigDigits.supports("1b"));
    Test.assert(!BigDigits.supports(""));
    return true;
}

(:test)
function decimalsAreSmallAndRaised(logger as Logger) as Boolean {
    var whole = BigDigits.width("35", 100);
    var frac = BigDigits.width("5", 60);
    Test.assert((BigDigits.width("35.5", 100) - (whole + frac)).abs() <= 1);
    Test.assertEqual(BigDigits.width("35.", 100), whole);
    Test.assertEqual(BigDigits.width("120", 100), 3 * BigDigits.width("1", 100));
    return true;
}

//! Review focus 4.
(:test)
function fitToShrinksWideValues(logger as Logger) as Boolean {
    Test.assertEqual(BigDigits.fitTo("88:88", 50, 1000), 50);
    var h = BigDigits.fitTo("1:02:05", 50, 100);
    Test.assert(h < 50);
    Test.assert(BigDigits.width("1:02:05", h) <= 100);
    return true;
}

//! Digits keep breathing room: 4 % of the cell width on each side (at least 6 px) and at most
//! 95 % of the free height.
(:test)
function fitHeightKeepsMargins(logger as Logger) as Boolean {
    Test.assertEqual(BigDigits.sideMargin(240), 9);
    Test.assertEqual(BigDigits.sideMargin(50), 6);
    Test.assertEqual(BigDigits.innerWidth(240), 222);
    var h = BigDigits.fitHeight("888", 240, 232);
    Test.assert(h <= 232 * 95 / 100);
    Test.assert(BigDigits.width("888", h) <= BigDigits.innerWidth(240));
    // A tall, narrow cell is limited by width; a wide, short one by height.
    Test.assertEqual(BigDigits.fitHeight("88", 470, 100), 95);
    Test.assert(BigDigits.width("88.8", BigDigits.fitHeight("88.8", 140, 400)) <= BigDigits.innerWidth(140));
    return true;
}

(:test)
function widthScalesWithHeight(logger as Logger) as Boolean {
    Test.assertEqual(BigDigits.width("8", DigitGlyphs.CAP), DigitGlyphs.ADVANCE[8]);
    var w100 = BigDigits.width("88.8", 100);
    var w200 = BigDigits.width("88.8", 200);
    Test.assert((w200 - 2 * w100).abs() <= 1);
    Test.assertEqual(BigDigits.width("88", 100), 2 * BigDigits.width("8", 100));
    var h = BigDigits.heightForWidth("88.8", w200);
    Test.assert((h - 200).abs() <= 1);
    return true;
}
