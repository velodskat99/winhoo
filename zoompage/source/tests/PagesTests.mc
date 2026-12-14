import Toybox.Lang;
import Toybox.Test;

//! Page switching and wind overlay rules.

function tapIs(r as [Number, Boolean, Boolean], page as Number, open as Boolean, switched as Boolean) as Boolean {
    return r[0] == page && r[1] == open && r[2] == switched;
}

function settleIs(r as [Number, Boolean], page as Number, open as Boolean) as Boolean {
    return r[0] == page && r[1] == open;
}

(:test)
function tapSwitchesPages(logger as Logger) as Boolean {
    Test.assert(tapIs(Pages.tap(1, false, false, 4, 5, true), 2, false, true));
    Test.assert(tapIs(Pages.tap(2, false, false, 5, 5, true), 1, false, true));
    return true;
}

(:test)
function tapDoesNothingWhenPage2Off(logger as Logger) as Boolean {
    Test.assert(tapIs(Pages.tap(1, false, false, 4, Pages.OFF, true), 1, false, false));
    Test.assert(tapIs(Pages.tap(1, false, false, ZoomLayout.WIND_PAGE, Pages.OFF, true), 1, false, false));
    return true;
}

(:test)
function windCellOpensAndAnyTapCloses(logger as Logger) as Boolean {
    Test.assert(tapIs(Pages.tap(1, false, true, 4, 5, true), 1, true, false));
    Test.assert(tapIs(Pages.tap(1, true, false, 4, 5, true), 1, false, false));
    Test.assert(tapIs(Pages.tap(2, true, true, 5, 5, true), 2, false, false));
    return true;
}

(:test)
function windPageSwitchesOnAnyTap(logger as Logger) as Boolean {
    Test.assert(tapIs(Pages.tap(1, false, false, ZoomLayout.WIND_PAGE, 5, true), 2, false, true));
    Test.assert(tapIs(Pages.tap(2, false, true, ZoomLayout.WIND_PAGE, ZoomLayout.WIND_PAGE, true), 1, false, true));
    return true;
}

(:test)
function noTouchStaysOnPage1(logger as Logger) as Boolean {
    Test.assert(!Pages.twoPages(5, false));
    Test.assert(tapIs(Pages.tap(1, false, true, 4, 5, false), 1, false, false));
    Test.assert(settleIs(Pages.settle(2, false, 5, false, 5, false), 1, false));
    return true;
}

(:test)
function settingsTurnPage2Off(logger as Logger) as Boolean {
    Test.assert(settleIs(Pages.settle(2, true, 5, true, Pages.OFF, true), 1, false));
    Test.assert(settleIs(Pages.settle(2, false, 6, false, 6, true), 2, false));
    return true;
}

(:test)
function settingsCloseOverlayWithoutWindCell(logger as Logger) as Boolean {
    Test.assert(settleIs(Pages.settle(1, true, 4, false, 5, true), 1, false));
    Test.assert(settleIs(Pages.settle(1, true, 4, true, 5, true), 1, true));
    Test.assert(settleIs(Pages.settle(1, true, ZoomLayout.WIND_PAGE, true, 5, true), 1, false));
    return true;
}

(:test)
function hasWindLooksAtShownCells(logger as Logger) as Boolean {
    var f = [0, 2, 13, 4, 6, 7, 8, 9, 10] as Array<Number>;
    Test.assert(Pages.hasWind(f, 4));
    Test.assert(!Pages.hasWind(f, 2));
    Test.assert(!Pages.hasWind(f, ZoomLayout.WIND_PAGE));
    Test.assert(!Pages.hasWind(f, Pages.OFF));
    Test.assertEqual(Pages.levelOf(1, 4, 5), 4);
    Test.assertEqual(Pages.levelOf(2, 4, 5), 5);
    return true;
}

(:test)
function di2CellNeedsAReachablePage(logger as Logger) as Boolean {
    var d = FieldFormat.F_DI2;
    var plain = FieldFormat.DEFAULT_FIELDS;
    var p1 = [0, 2, 4, 6, d, 1, 3, 5, 7] as Array<Number>;           // Di2 in cell 5
    var p2 = [d, 0, 2, 4, 6, 1, 3, 5, 7] as Array<Number>;           // Di2 in cell 1
    Test.assert(Pages.shows(d, p1, 4, plain, 4, true));              // level 4 = 5 cells
    Test.assert(!Pages.shows(d, p1, 3, plain, 4, true));             // level 3 = 3 cells: cell 5 hidden
    Test.assert(!Pages.shows(d, p1, ZoomLayout.WIND_PAGE, plain, 4, true));
    Test.assert(Pages.shows(d, plain, 4, p2, 4, true));
    Test.assert(!Pages.shows(d, plain, 4, p2, Pages.OFF, true));     // page 2 off
    Test.assert(!Pages.shows(d, plain, 4, p2, 4, false));            // no touch: no page 2
    return true;
}
