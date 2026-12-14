import Toybox.Lang;

//! Pure rules for the two virtual pages and the wind overlay (no drawing, no storage).
//! Pages are numbered 1 and 2; a tap switches between them on touch screens.
module Pages {
    //! "Page 2 cells" setting value for "page 2 off" (ZoomLayout levels are 1..6, WIND_PAGE is 0).
    const OFF = 7;
    //! Default level of page 2 (9 cells).
    const DEFAULT_P2_LEVEL = 6;
    //! How long the hint after a page switch stays visible.
    const HINT_MS = 2000;

    //! Whether page 2 can be reached.
    function twoPages(p2Level as Number, touch as Boolean) as Boolean {
        return touch && p2Level != OFF;
    }

    //! The level setting of the given page.
    function levelOf(page as Number, p1Level as Number, p2Level as Number) as Number {
        return page == 2 ? p2Level : p1Level;
    }

    //! Whether a wind cell is among the cells shown at this level.
    function hasWind(fields as Array<Number>, level as Number) as Boolean {
        return hasCode(fields, level, FieldFormat.F_WIND);
    }

    //! Whether a cell showing this field code is among the cells shown at this level.
    function hasCode(fields as Array<Number>, level as Number, code as Number) as Boolean {
        if (level == ZoomLayout.WIND_PAGE || level == OFF) {
            return false;
        }
        var n = ZoomLayout.cellCount(level);
        if (n > fields.size()) {
            n = fields.size();
        }
        for (var i = 0; i < n; i++) {
            if (fields[i] == code) {
                return true;
            }
        }
        return false;
    }

    //! Whether a shown page has a cell with this field code: page 1, or page 2 when it can be reached.
    function shows(code as Number, fields1 as Array<Number>, level1 as Number, fields2 as Array<Number>,
                   level2 as Number, touch as Boolean) as Boolean {
        return hasCode(fields1, level1, code) || (twoPages(level2, touch) && hasCode(fields2, level2, code));
    }

    //! Handles a tap. Returns [page, windOpen, switched]; level is the current page's level.
    function tap(page as Number, windOpen as Boolean, hitWind as Boolean, level as Number,
                 p2Level as Number, touch as Boolean) as [Number, Boolean, Boolean] {
        if (!touch) {
            return [page, windOpen, false];
        }
        var other = 3 - page;
        var two = twoPages(p2Level, touch);
        if (level == ZoomLayout.WIND_PAGE) {
            return two ? [other, false, true] : [page, false, false];
        }
        if (windOpen) {
            return [page, false, false];
        }
        if (hitWind) {
            return [page, true, false];
        }
        return two ? [other, false, true] : [page, windOpen, false];
    }

    //! Normalizes page and overlay after a settings change. level and hasWind describe the
    //! current page under the new settings. Returns [page, windOpen].
    function settle(page as Number, windOpen as Boolean, level as Number, hasWind as Boolean,
                    p2Level as Number, touch as Boolean) as [Number, Boolean] {
        if (page == 2 && !twoPages(p2Level, touch)) {
            return [1, false];
        }
        return [page, windOpen && level != ZoomLayout.WIND_PAGE && hasWind];
    }
}
