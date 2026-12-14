import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Pure geometry for the zoom levels (no drawing). Levels 1..6 show 1, 2, 3, 5, 7 or 9 cells;
//! the first cell always spans its row and the others go two per row.
module ZoomLayout {
    const LEVEL_COUNTS = [1, 2, 3, 5, 7, 9] as Array<Number>;
    const MAX_LEVEL = 6;
    const MIN_ROW_PX = 56;
    //! "Cells shown" setting value that shows the wind page instead of cells.
    const WIND_PAGE = 0;
    const DEFAULT_LEVEL = 5;
    const LABEL_PCT = 48;
    const FALLBACK_PCT = 37;
    const MIN_HALF_DIGIT_PX = 36;
    //! Shared numeric height fits three full digits and one raised fraction digit.
    const HALF_TEMPLATE = "888.8";
    //! Keep LARGE eligibility tied to clock clearance so wider numeric digits cannot displace a title or shrink the top row.
    const CLOCK_TEMPLATE = "88:88";
    const LABEL_FONTS = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL,
                         Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;

    function clamp(v as Number, lo as Number, hi as Number) as Number {
        if (v < lo) {
            return lo;
        }
        if (v > hi) {
            return hi;
        }
        return v;
    }

    //! Right edge of a cell's label: the same x where the digits end.
    function labelRight(x as Number, cw as Number) as Number {
        return x + cw - BigDigits.sideMargin(cw);
    }

    //! Zone-fill rectangle [x, y, w, h] of a cell: each side that meets a neighbour is pulled in by half
    //! the gap, so filled neighbours stay apart. Sides on the field edge (0..fieldW, areaTop..areaBottom) stay put.
    function cellFill(c as Array<Number>, fieldW as Number, areaTop as Number, areaBottom as Number,
                      gap as Number) as Array<Number> {
        var half = gap / 2;
        var x1 = c[0] > 0 ? c[0] + half : c[0];
        var x2 = c[0] + c[2] < fieldW ? c[0] + c[2] - half : c[0] + c[2];
        var y1 = c[1] > areaTop ? c[1] + half : c[1];
        var y2 = c[1] + c[3] < areaBottom ? c[1] + c[3] - half : c[1] + c[3];
        return [x1, y1, x2 - x1, y2 - y1] as Array<Number>;
    }

    function cellCount(level as Number) as Number {
        return LEVEL_COUNTS[clamp(level, 1, MAX_LEVEL) - 1];
    }

    //! Cells per row, top to bottom.
    function rowPattern(level as Number) as Array<Number> {
        var n = cellCount(level);
        if (n == 2) {
            return [1, 1] as Array<Number>;
        }
        var rows = [1] as Array<Number>;
        for (var left = n - 1; left > 0; left -= 2) {
            rows.add(2);
        }
        return rows;
    }

    function rowCount(level as Number) as Number {
        return rowPattern(level).size();
    }

    //! Shortest row that still reads well: 56 px, or a ninth of the screen on tall screens.
    function minRowHeight(screenH as Number) as Number {
        var h = screenH / 9;
        return h > MIN_ROW_PX ? h : MIN_ROW_PX;
    }

    //! The normal (shortest) row height. Levels 1-2 share the height evenly; on levels 3-6 the top row
    //! counts as 1.5 rows, so every other row is h * 2 / (2n + 1).
    function rowHeight(level as Number, h as Number) as Number {
        var n = rowCount(level);
        if (clamp(level, 1, MAX_LEVEL) <= 2) {
            return h / n;
        }
        return h * 2 / (2 * n + 1);
    }

    //! The level to show: the highest one up to the stored level whose normal rows are at least
    //! minRowHeight(screenH) tall (the tall top row counted); 1 when none fits.
    function levelFor(stored as Number, fieldH as Number, screenH as Number) as Number {
        var minH = minRowHeight(screenH);
        var best = 1;
        for (var level = 1; level <= clamp(stored, 1, MAX_LEVEL); level++) {
            if (rowHeight(level, fieldH) >= minH) {
                best = level;
            }
        }
        return best;
    }

    function bottomPad(ch as Number) as Number {
        return ch / 25 > 4 ? ch / 25 : 4;
    }

    //! Uppercase titles start at y + 2. Leave two pixels below the baseline.
    function labelBlock(font as Graphics.FontDefinition) as Number {
        return 2 + Math.round(Graphics.getFontAscent(font).toFloat()).toNumber() + 2;
    }

    //! Keep the font scale based on line height, but test digit clearance with the actual block.
    function labelFontIndex(w as Number, rowH as Number, heights as Array<Number>, largeBlock as Number) as Number {
        var maxH = rowH * FALLBACK_PCT / 100;
        var fallback = 1;
        while (fallback + 1 < heights.size() && heights[fallback] > maxH) {
            fallback++;
        }
        if (heights[0] > rowH * LABEL_PCT / 100) {
            return fallback;
        }
        var digits = BigDigits.fitHeight(CLOCK_TEMPLATE, w / 2, rowH - largeBlock - bottomPad(rowH));
        if (digits < MIN_HALF_DIGIT_PX) {
            return fallback;
        }
        // A newly eligible LARGE must also preserve the previous fallback's digits.
        // The width cap is identical for both fonts, so reaching it always suffices.
        if ((rowH - heights[0] - 4) * 85 / 100 < MIN_HALF_DIGIT_PX) {
            var previous = (rowH - heights[fallback] - 4) * 85 / 100;
            if (digits < previous && digits < BigDigits.heightForWidth(CLOCK_TEMPLATE, BigDigits.innerWidth(w / 2))) {
                return fallback;
            }
        }
        return 0;
    }

    //! Digit cap height of a cell: full rows fit "888", half cells HALF_TEMPLATE (at most DIGIT_PCT % of freeH).
    function digitHeight(fullRow as Boolean, cw as Number, freeH as Number) as Number {
        return BigDigits.fitHeight(fullRow ? "888" : HALF_TEMPLATE, cw, freeH);
    }

    //! Half cells always take the page height, even on the wider side of an odd split.
    function cellDigitHeight(fullRow as Boolean, cw as Number, freeH as Number, halfH as Number) as Number {
        return fullRow ? digitHeight(true, cw, freeH) : halfH;
    }

    //! The one digit height every half cell of a page uses. w / 2 is the narrower half of an odd width.
    function halfDigitHeight(w as Number, rowH as Number, labelH as Number) as Number {
        return digitHeight(false, w / 2, rowH - labelH - bottomPad(rowH));
    }

    //! Index of the cell [x, y, w, h] that contains the point, or -1.
    function cellAt(cells as Array<Array<Number>>, x as Number, y as Number) as Number {
        for (var i = 0; i < cells.size(); i++) {
            var c = cells[i];
            if (x >= c[0] && x < c[0] + c[2] && y >= c[1] && y < c[1] + c[3]) {
                return i;
            }
        }
        return -1;
    }

    //! [x, y, w, h] per cell, in order. Levels 1-2: rows share the height (the last row takes the
    //! remainder). Levels 3-6: every row is rowHeight() tall except the top one, which takes the rest
    //! (about 1.5 rows). In two-cell rows the left cell is w/2 wide.
    function cells(level as Number, x as Number, y as Number, w as Number, h as Number) as Array<Array<Number>> {
        var rows = rowPattern(level);
        var n = rows.size();
        var rowH = rowHeight(level, h);
        var weighted = clamp(level, 1, MAX_LEVEL) > 2;
        var firstH = weighted ? h - (n - 1) * rowH : rowH;
        var out = [] as Array<Array<Number>>;
        for (var r = 0; r < n; r++) {
            var top = r == 0 ? y : y + firstH + (r - 1) * rowH;
            var rh = r == 0 ? firstH : rowH;
            if (!weighted && r == n - 1) {
                rh = y + h - top;
            }
            if (rows[r] == 1) {
                out.add([x, top, w, rh] as Array<Number>);
            } else {
                var lw = w / 2;
                out.add([x, top, lw, rh] as Array<Number>);
                out.add([x + lw, top, w - lw, rh] as Array<Number>);
            }
        }
        return out;
    }
}
