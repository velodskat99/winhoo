import Toybox.System;
import Toybox.Lang;
import Toybox.Graphics;
import Toybox.Test;

//! Zoom Page logic tests. The shared wind tests (shared/tests) run in this build too.
//! Run: monkeyc --unit-test ... then monkeydo <prg> edge1040 -t

function sameCell(a as Array<Number>, b as Array<Number>) as Boolean {
    return a[0] == b[0] && a[1] == b[1] && a[2] == b[2] && a[3] == b[3];
}

(:test)
function cellsForLevel4(logger as Logger) as Boolean {
    // Levels 3-6: rows share h * 2 / (2n + 1); the top row is 1.5 rows tall.
    var cells = ZoomLayout.cells(4, 0, 0, 200, 300);
    Test.assertEqual(cells.size(), 5);
    Test.assert(sameCell(cells[0], [0, 0, 200, 130]));
    Test.assert(sameCell(cells[1], [0, 130, 100, 85]));
    Test.assert(sameCell(cells[2], [100, 130, 100, 85]));
    Test.assert(sameCell(cells[3], [0, 215, 100, 85]));
    Test.assert(sameCell(cells[4], [100, 215, 100, 85]));
    return true;
}

(:test)
function cellsTakeRemainderAndOffset(logger as Logger) as Boolean {
    // The top row takes the leftover pixels; the right cell takes the odd pixel of width.
    var cells = ZoomLayout.cells(4, 0, 10, 201, 301);
    Test.assert(sameCell(cells[0], [0, 10, 201, 129]));
    Test.assert(sameCell(cells[1], [0, 139, 100, 86]));
    Test.assert(sameCell(cells[2], [100, 139, 101, 86]));
    Test.assert(sameCell(cells[4], [100, 225, 101, 86]));
    return true;
}

(:test)
function cellsEdge1040Pages(logger as Logger) as Boolean {
    var nine = ZoomLayout.cells(6, 0, 0, 282, 470);
    Test.assert(sameCell(nine[0], [0, 0, 282, 130]));
    Test.assert(sameCell(nine[1], [0, 130, 141, 85]));
    Test.assert(sameCell(nine[8], [141, 385, 141, 85]));
    var seven = ZoomLayout.cells(5, 0, 0, 282, 470);
    Test.assert(sameCell(seven[0], [0, 0, 282, 158]));
    Test.assert(sameCell(seven[6], [141, 366, 141, 104]));
    return true;
}

(:test)
function cellsLevels1And2Unchanged(logger as Logger) as Boolean {
    var one = ZoomLayout.cells(1, 0, 10, 282, 460);
    Test.assert(sameCell(one[0], [0, 10, 282, 460]));
    var two = ZoomLayout.cells(2, 0, 0, 282, 471);
    Test.assert(sameCell(two[0], [0, 0, 282, 235]));
    Test.assert(sameCell(two[1], [0, 235, 282, 236]));
    return true;
}

(:test)
function rowPatterns(logger as Logger) as Boolean {
    var expected = [[1], [1, 1], [1, 2], [1, 2, 2], [1, 2, 2, 2], [1, 2, 2, 2, 2]];
    for (var level = 1; level <= 6; level++) {
        var got = ZoomLayout.rowPattern(level);
        var want = expected[level - 1] as Array<Number>;
        Test.assertEqual(got.size(), want.size());
        for (var i = 0; i < want.size(); i++) {
            Test.assertEqual(got[i], want[i]);
        }
        Test.assertEqual(ZoomLayout.cells(level, 0, 0, 100, 100).size(), ZoomLayout.LEVEL_COUNTS[level - 1]);
    }
    return true;
}

(:test)
function rowHeights(logger as Logger) as Boolean {
    Test.assertEqual(ZoomLayout.rowHeight(1, 470), 470);
    Test.assertEqual(ZoomLayout.rowHeight(2, 470), 235);
    Test.assertEqual(ZoomLayout.rowHeight(3, 470), 188);
    Test.assertEqual(ZoomLayout.rowHeight(4, 470), 134);
    Test.assertEqual(ZoomLayout.rowHeight(5, 470), 104);
    Test.assertEqual(ZoomLayout.rowHeight(6, 470), 85);
    Test.assertEqual(ZoomLayout.minRowHeight(470), 56);
    Test.assertEqual(ZoomLayout.minRowHeight(800), 88);
    return true;
}

(:test)
function levelForFitsRows(logger as Logger) as Boolean {
    // Every row, the tall top row counted, must be at least minRowHeight(screenH).
    Test.assertEqual(ZoomLayout.levelFor(6, 470, 470), 6);
    Test.assertEqual(ZoomLayout.levelFor(6, 235, 470), 4);   // 7 cells would leave 52 px rows
    Test.assertEqual(ZoomLayout.levelFor(3, 235, 470), 3);
    Test.assertEqual(ZoomLayout.levelFor(2, 40, 470), 1);
    Test.assertEqual(ZoomLayout.levelFor(0, 470, 470), 1);
    Test.assertEqual(ZoomLayout.levelFor(9, 800, 800), 6);
    return true;
}

//! Which cell a tap lands in (field coordinates); -1 outside every cell.
(:test)
function cellAtFindsCells(logger as Logger) as Boolean {
    var cells = ZoomLayout.cells(4, 0, 0, 200, 300);
    Test.assertEqual(ZoomLayout.cellAt(cells, 10, 10), 0);
    Test.assertEqual(ZoomLayout.cellAt(cells, 100, 129), 0);
    Test.assertEqual(ZoomLayout.cellAt(cells, 100, 130), 2);
    Test.assertEqual(ZoomLayout.cellAt(cells, 150, 150), 2);
    Test.assertEqual(ZoomLayout.cellAt(cells, 199, 299), 4);
    Test.assertEqual(ZoomLayout.cellAt(cells, 200, 10), -1);
    Test.assertEqual(ZoomLayout.cellAt(cells, 10, -1), -1);
    return true;
}

(:test)
function ignoresTapWithin500ms(logger as Logger) as Boolean {
    var f = new TapFilter();
    Test.assert(f.accept(0));
    Test.assert(!f.accept(300));
    Test.assert(!f.accept(700));
    Test.assert(f.accept(1300));
    return true;
}

(:test)
function powerAverager3s(logger as Logger) as Boolean {
    var p = new PowerAverager();
    p.add(100);
    p.add(200);
    p.add(300);
    p.add(400);
    Test.assertEqual(p.value(), 300);
    return true;
}

(:test)
function powerAveragerNullWithoutData(logger as Logger) as Boolean {
    var p = new PowerAverager();
    Test.assert(p.value() == null);
    p.add(null);
    p.add(null);
    Test.assert(p.value() == null);
    p.add(250);
    Test.assertEqual(p.value(), 250);
    return true;
}

(:test)
function gradeOnSteadyClimb(logger as Logger) as Boolean {
    var g = new GradeCalc();
    for (var i = 0; i <= 20; i++) {
        g.update(i * 5.0, 100.0 + i * 0.25, 5.0);
    }
    Test.assertEqual(g.value(), 5);
    return true;
}

(:test)
function gradeOnDescent(logger as Logger) as Boolean {
    var g = new GradeCalc();
    for (var i = 0; i <= 20; i++) {
        g.update(i * 5.0, 100.0 - i * 0.4, 5.0);
    }
    Test.assertEqual(g.value(), -8);
    return true;
}

(:test)
function gradeNullBelow5kmh(logger as Logger) as Boolean {
    var g = new GradeCalc();
    for (var i = 0; i <= 20; i++) {
        g.update(i * 5.0, 100.0 + i * 0.25, 5.0);
    }
    g.update(100.0, 105.0, 1.0);
    Test.assert(g.value() == null);
    return true;
}

(:test)
function gradeIgnoresNoDistance(logger as Logger) as Boolean {
    var g = new GradeCalc();
    for (var i = 0; i < 5; i++) {
        g.update(100.0, 10.0 + i, 5.0);
    }
    Test.assert(g.value() == null);
    return true;
}

(:test)
function hrZones(logger as Logger) as Boolean {
    var zones = [90, 120, 140, 155, 170, 185];
    Test.assertEqual(Zones.hrZone(100, zones), 1);
    Test.assertEqual(Zones.hrZone(150, zones), 3);
    Test.assertEqual(Zones.hrZone(190, zones), 5);
    return true;
}

(:test)
function zonesZeroWithoutData(logger as Logger) as Boolean {
    Test.assertEqual(Zones.hrZone(null, [90, 120, 140, 155, 170, 185]), 0);
    Test.assertEqual(Zones.hrZone(130, null), 0);
    Test.assertEqual(Zones.powerZone(200, 0), 0);
    Test.assertEqual(Zones.powerZone(null, 250), 0);
    Test.assertEqual(Zones.speedTrend(null, 8.0), 0);
    Test.assert(Zones.zoneColor(0) == null);
    return true;
}

(:test)
function powerZonesFromFtp(logger as Logger) as Boolean {
    Test.assertEqual(Zones.powerZone(100, 200), 1);
    Test.assertEqual(Zones.powerZone(160, 200), 3);
    Test.assertEqual(Zones.powerZone(230, 200), 5);
    Test.assertEqual(Zones.speedTrend(9.0, 8.0), 1);
    Test.assertEqual(Zones.speedTrend(7.0, 8.0), -1);
    Test.assertEqual(Zones.zoneColor(5), 0xB00020);
    return true;
}

//! Wahoo-style zone fill: only the current heart-rate and 3 s power cells take their zone colour.
(:test)
function fieldZoneForHrAndPower(logger as Logger) as Boolean {
    var zones = [100, 130, 150, 165, 180, 195];
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_HR, 172, zones, null, 0), 4);
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_POWER3S, null, null, 245, 200), 5);
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_POWER3S, null, null, 245, 0), 0);
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_AVG_HR, 172, zones, null, 0), 0);
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_SPEED, 172, zones, 245, 200), 0);
    Test.assertEqual(Zones.fieldZone(FieldFormat.F_HR, null, zones, null, 0), 0);
    return true;
}

(:test)
function textOnZoneColours(logger as Logger) as Boolean {
    var fills = [0xAAAAAA, 0x378ADD, 0x4CD964, 0xFFB000, 0xB00020] as Array<Number>;
    var ink = [0x000000, 0xFFFFFF, 0x000000, 0x000000, 0xFFFFFF] as Array<Number>;
    for (var i = 0; i < fills.size(); i++) {
        Test.assertEqual(Zones.zoneColor(i + 1), fills[i]);
        Test.assertEqual(Zones.zoneText(i + 1), ink[i]);
    }
    // textOn() still picks black for the Z2 blue; only zoneText() forces white.
    Test.assertEqual(Zones.textOn(0x378ADD), 0x000000);
    Test.assertEqual(Zones.textOn(0x000000), 0xFFFFFF);
    Test.assertEqual(Zones.textOn(0xFFFFFF), 0x000000);
    // Adjacent greys straddle the WCAG crossover. The old brightness rule chose white on both.
    Test.assertEqual(Zones.textOn(0x757575), 0xFFFFFF);
    Test.assertEqual(Zones.textOn(0x767676), 0x000000);
    Test.assertEqual(Zones.textOn(0x1D9E75), 0x000000);
    return true;
}

(:test)
function zoneContrast(logger as Logger) as Boolean {
    var extremes = Zones.contrast(0x000000, 0xFFFFFF);
    Test.assert(extremes > 20.999 && extremes < 21.001);
    Test.assertEqual(Zones.contrast(0xAAAAAA, 0xAAAAAA), 1.0);
    var ratios = [9.04, 3.59, 11.42, 11.46, 7.32] as Array<Float>;
    for (var i = 0; i < ratios.size(); i++) {
        var fill = Zones.COLORS[i];
        var ratio = Zones.contrast(fill, Zones.zoneText(i + 1));
        // Z2 (index 1): Kevin chose the original blue 0x378ADD with white text on 2026-12-13 (3.59:1).
        Test.assert(ratio >= (i == 1 ? 3.5 : 7.0));
        Test.assert(ratio > ratios[i] - 0.01 && ratio < ratios[i] + 0.01);
    }
    return true;
}

(:test)
function timerFormat(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.timer(65000), "1:05");
    Test.assertEqual(FieldFormat.timer(3725000), "1:02:05");
    Test.assertEqual(FieldFormat.timer(null), "n/a");
    return true;
}

(:test)
function timerShowsNotStarted(logger as Logger) as Boolean {
    // TIME and LAP T.: "--:--" until the activity timer runs; a new lap starts at 0:00.
    Test.assertEqual(FieldFormat.timerText(null, null), "--:--");
    Test.assertEqual(FieldFormat.timerText(0, 0), "--:--");
    Test.assertEqual(FieldFormat.timerText(65000, 65000), "1:05");
    Test.assertEqual(FieldFormat.timerText(0, 65000), "0:00");
    Test.assertEqual(FieldFormat.timerText(null, 65000), "n/a");
    Test.assert(BigDigits.supports(FieldFormat.NOT_STARTED));
    return true;
}

(:test)
function valueFormats(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.speed(10.0, true), "36.0");
    Test.assertEqual(FieldFormat.speed(10.0, false), "22.4");
    Test.assertEqual(FieldFormat.speed(null, true), "n/a");
    Test.assertEqual(FieldFormat.distance(42345.0, true), "42.3");
    Test.assertEqual(FieldFormat.elevation(100.0, false), "328");
    Test.assertEqual(FieldFormat.integer(-3.4), "-3");
    Test.assertEqual(FieldFormat.integer(null), "n/a");
    Test.assertEqual(FieldFormat.clock(13, 5, false), "1:05");
    Test.assertEqual(FieldFormat.clock(13, 5, true), "13:05");
    Test.assertEqual(FieldFormat.clock(0, 7, false), "12:07");
    return true;
}

(:test)
function fillRectsLeaveGaps(logger as Logger) as Boolean {
    // 5 cells on a 400 x 300 field starting at y 0: full-width first row, then two rows of two.
    var cells = ZoomLayout.cells(4, 0, 0, 400, 300);
    var top = ZoomLayout.cellFill(cells[0], 400, 0, 300, 6);
    var left = ZoomLayout.cellFill(cells[1], 400, 0, 300, 6);
    var right = ZoomLayout.cellFill(cells[2], 400, 0, 300, 6);
    var below = ZoomLayout.cellFill(cells[3], 400, 0, 300, 6);
    // Screen edges stay filled.
    Test.assertEqual(top[0], 0);
    Test.assertEqual(top[0] + top[2], 400);
    Test.assertEqual(top[1], 0);
    Test.assertEqual(left[0], 0);
    Test.assertEqual(right[0] + right[2], 400);
    Test.assertEqual(below[1] + below[3] <= 300, true);
    // Side by side: a gap between them.
    Test.assertEqual(left[0] + left[2] < right[0], true);
    // Stacked: gap above and below.
    Test.assertEqual(top[1] + top[3] < left[1], true);
    Test.assertEqual(left[1] + left[3] < below[1], true);
    return true;
}

(:test)
function labelRightSharesDigitEdge(logger as Logger) as Boolean {
    // Digits end at x + cw - sideMargin (4 % of the cell width, at least 6 px).
    Test.assertEqual(ZoomLayout.labelRight(0, 480), 480 - 19);
    Test.assertEqual(ZoomLayout.labelRight(100, 200), 100 + 200 - 8);
    Test.assertEqual(ZoomLayout.labelRight(10, 50), 10 + 50 - 6);
    return true;
}

(:test)
function labelFontIndexPicks(logger as Logger) as Boolean {
    var heights = [40, 31, 26, 24, 18] as Array<Number>;
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 85, heights, 36), 0);
    // 38 px clears the floor but would lose 3 px versus the old MEDIUM layout.
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 85, heights, 40), 1);
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 80, heights, 36), 2);
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 66, heights, 36), 3);
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 40, heights, 36), 4);
    // On 246 px screens clocks still cap at 35 px, so keep the previous label.
    Test.assertEqual(ZoomLayout.labelFontIndex(246, 104, heights, 36), 1);
    Test.assertEqual(ZoomLayout.labelFontIndex(282, 85, [41, 31, 26, 24, 18], 36), 1);
    return true;
}

(:test)
function representativeLabelRows(logger as Logger) as Boolean {
    // Synthetic ascents 32/25/21/19/14 plus the top offset and gap.
    var heights = [40, 31, 26, 24, 18] as Array<Number>;
    var blocks = [36, 29, 25, 23, 18] as Array<Number>;
    var cases = [[246, 56, 4, 32], [246, 58, 4, 34], [246, 71, 2, 39],
                 [282, 84, 0, 41], [282, 85, 0, 42], [282, 86, 0, 43],
                 [282, 87, 0, 44], [282, 104, 0, 52], [480, 120, 0, 76]] as Array<Array<Number>>;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i];
        var idx = ZoomLayout.labelFontIndex(c[0], c[1], heights, blocks[0]);
        Test.assertEqual(idx, c[2]);
        Test.assertEqual(ZoomLayout.halfDigitHeight(c[0], c[1], blocks[idx]), c[3]);
    }
    return true;
}

(:test)
function halfDigitBudget(logger as Logger) as Boolean {
    var widths = [246, 279, 282, 480] as Array<Number>;
    var heights = [40, 31, 26, 24, 18] as Array<Number>;
    var blocks = [36, 29, 25, 23, 18] as Array<Number>;
    for (var i = 0; i < widths.size(); i++) {
        var w = widths[i];
        var inner = BigDigits.innerWidth(w / 2);
        var cap = inner * 250 / 776;
        for (var row = 56; row <= 120; row++) {
            // Reproduce the previous selection independently, including the LARGE promotion.
            var old = 1;
            while (old < 4 && heights[old] > row * 37 / 100) {
                old++;
            }
            var large = (row - blocks[0] - 4) * 95 / 100;
            var prior = (row - heights[old] - 4) * 85 / 100;
            if (heights[0] <= row * 48 / 100 && cap >= 36 && large >= 36 &&
                ((row - heights[0] - 4) * 85 / 100 >= 36 || large >= prior || large >= cap)) {
                old = 0;
            }
            // bottomPad is 4 throughout rows 56..120.
            var before = (row - blocks[old] - 4) * 95 / 100;
            before = before < cap ? before : cap;
            var idx = ZoomLayout.labelFontIndex(w, row, heights, blocks[0]);
            var block = blocks[idx];
            var half = ZoomLayout.halfDigitHeight(w, row, block);
            Test.assert(idx <= old);
            Test.assert(half >= before);
            Test.assert(BigDigits.width(ZoomLayout.HALF_TEMPLATE, half) <= inner);
            var clockH = BigDigits.fitTo("12:34", half, inner);
            Test.assert(clockH >= before && clockH <= half);
            Test.assert(BigDigits.width("12:34", clockH) <= inner);
            var box = WindArrow.box(0, 0, w / 2, block, row - 4, half);
            Test.assert(WindArrow.drawSize(box[2]) >= WindArrow.MIN_S);
            Test.assert(block + half + ZoomLayout.bottomPad(row) <= row);
            var free = row - block - ZoomLayout.bottomPad(row);
            Test.assertEqual(ZoomLayout.cellDigitHeight(false, w / 2, free, half), half);
            Test.assertEqual(ZoomLayout.cellDigitHeight(false, w - w / 2, free, half), half);
        }
    }
    return true;
}

(:test)
function labelFontEdge1040(logger as Logger) as Boolean {
    var heights = [] as Array<Number>;
    for (var i = 0; i < ZoomLayout.LABEL_FONTS.size(); i++) {
        heights.add(Graphics.getFontHeight(ZoomLayout.LABEL_FONTS[i]));
    }
    Test.assertEqual(ZoomLayout.LABEL_FONTS[0], Graphics.FONT_LARGE);
    Test.assertEqual(ZoomLayout.LABEL_FONTS[1], Graphics.FONT_MEDIUM);
    var large = ZoomLayout.labelBlock(Graphics.FONT_LARGE);
    for (var level = 5; level <= 6; level++) {
        var row = ZoomLayout.rowHeight(level, 470);
        var idx = ZoomLayout.labelFontIndex(282, row, heights, large);
        var block = ZoomLayout.labelBlock(ZoomLayout.LABEL_FONTS[idx]);
        var digits = ZoomLayout.halfDigitHeight(282, row, block);
        System.println("1040 row=" + row + " block=" + block + " font=" + idx + " digits=" + digits);
        Test.assert(idx <= 1);
        Test.assert(digits >= 36);
        Test.assert(block + digits + ZoomLayout.bottomPad(row) <= row);
    }
    return true;
}

(:test)
function digitHeights(logger as Logger) as Boolean {
    var half = ZoomLayout.digitHeight(false, 141, 58);
    Test.assertEqual(half, 52);
    Test.assertEqual(BigDigits.fitTo("12:34", half, BigDigits.innerWidth(141)), 41);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 103), 97);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 131), 124);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 38), 36);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 37), 35);
    Test.assertEqual(ZoomLayout.bottomPad(158), 6);
    Test.assertEqual(ZoomLayout.bottomPad(130), 5);
    Test.assertEqual(ZoomLayout.bottomPad(85), 4);
    return true;
}

(:test)
function halfDigitHeightOddWidth(logger as Logger) as Boolean {
    // 279 px splits into 139 + 140: the shared height must fit the narrower cell.
    Test.assertEqual(ZoomLayout.halfDigitHeight(279, 85, 23), 51);
    Test.assertEqual(ZoomLayout.digitHeight(false, 140, 58), 52);
    Test.assert(BigDigits.width(ZoomLayout.HALF_TEMPLATE, 51) <= BigDigits.innerWidth(139));
    return true;
}

// di2Fill has no zone-fill argument: the view checks F_DI2 before _zoneFill.
(:test)
function di2LowBatteryFill(logger as Logger) as Boolean {
    Test.assertEqual(Zones.di2Fill(25, 0xFFFFFF), 0xF5C0C0);         // day: light red
    Test.assertEqual(Zones.textOn(0xF5C0C0), 0x000000);              // black text
    Test.assertEqual(Zones.di2Fill(0, 0x000000), 0x4F1A1A);          // night: dark red
    Test.assertEqual(Zones.textOn(0x4F1A1A), 0xFFFFFF);              // white text
    Test.assert(Zones.di2Fill(26, 0xFFFFFF) == null);
    Test.assert(Zones.di2Fill(null, 0x000000) == null);              // n/a: no fill
    return true;
}
