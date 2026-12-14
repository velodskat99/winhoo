import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

//! Field codes, labels and number formats (FieldFormat).

(:test)
function oldCodesUnchanged(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.F_SPEED, 0);
    Test.assertEqual(FieldFormat.F_WIND, 13);
    Test.assertEqual(FieldFormat.F_NONE, 14);
    Test.assertEqual(FieldFormat.F_GEAR, 22);
    Test.assertEqual(FieldFormat.F_TSS, 24);
    Test.assertEqual(FieldFormat.DEFAULT_FIELDS[7], FieldFormat.F_WIND);
    return true;
}

(:test)
function page1Defaults(logger as Logger) as Boolean {
    var want = [2, 16, 15, 4, 6, 22, 0, 13, 7];
    Test.assertEqual(FieldFormat.DEFAULT_FIELDS.size(), 9);
    for (var i = 0; i < 9; i++) { Test.assertEqual(FieldFormat.DEFAULT_FIELDS[i], want[i]); }
    Test.assertEqual(ZoomLayout.DEFAULT_LEVEL, 5);
    Test.assertEqual(Pages.DEFAULT_P2_LEVEL, 6);
    return true;
}

(:test)
function fieldOrderListsEveryCodeOnce(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.FIELD_ORDER.size(), FieldFormat.F_COUNT);
    for (var code = 0; code < FieldFormat.F_COUNT; code++) {
        var n = 0;
        for (var i = 0; i < FieldFormat.FIELD_ORDER.size(); i++) {
            if (FieldFormat.FIELD_ORDER[i] == code) { n++; }
        }
        Test.assertEqual(n, 1);
    }
    return true;
}

(:test)
function page2Defaults(logger as Logger) as Boolean {
    var want = [8, 7, 9, 18, 24, 23, 25, 13, 12];
    Test.assertEqual(FieldFormat.DEFAULT_FIELDS_P2.size(), 9);
    for (var i = 0; i < 9; i++) { Test.assertEqual(FieldFormat.DEFAULT_FIELDS_P2[i], want[i]); }
    return true;
}

(:test)
function labelsFollowUnits(logger as Logger) as Boolean {
    var k = Units.UNIT_KMH;
    Test.assertEqual(FieldFormat.label(FieldFormat.F_SPEED, true, true, k), "KPH");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_SPEED, false, true, k), "MPH");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_AVG_SPEED, true, true, k), "AVG KPH");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_DISTANCE, false, true, k), "MI");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_ASCENT, true, true, k), "ASC M");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_ALTITUDE, true, false, k), "ALT FT");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_POWER3S, true, true, k), "W 3S");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_AVG_HR, true, true, k), "AVG BPM");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_GRADE, true, true, k), "GRADE %");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_WIND, true, true, k), "WIND KPH");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_WIND, true, true, Units.UNIT_MS), "WIND M/S");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_WIND, true, true, Units.UNIT_KN), "WIND KT");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_NONE, true, true, k), "");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_CLOCK, true, true, k), "TIME");
    Test.assertEqual(FieldFormat.labelLong(FieldFormat.F_CLOCK, true, true, k), "TIME");
    Test.assertEqual(FieldFormat.label(FieldFormat.F_TIMER, true, true, k), "RIDE T.");
    Test.assertEqual(FieldFormat.labelLong(FieldFormat.F_TIMER, true, true, k), "RIDE TIME");
    return true;
}

(:test)
function newFieldLabelsAndTemplates(logger as Logger) as Boolean {
    var codes = [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25];
    var labels = ["LAP T.", "LAP W", "LAP BPM", "NP", "W/KG", "SUNSET", "BATT %", "GEAR", "KJ", "TSS", "DI2 %"];
    var templates = ["88:88", "888", "188", "888", "8.8", "88:88", "888", "88/88", "8888", "888", "888"];
    for (var i = 0; i < codes.size(); i++) {
        Test.assertEqual(FieldFormat.label(codes[i], true, true, Units.UNIT_KMH), labels[i]);
        Test.assertEqual(FieldFormat.template(codes[i]), templates[i]);
    }
    return true;
}

(:test)
function workAndTssFollowWkgInMenu(logger as Logger) as Boolean {
    var i = SettingChoices.indexOf(FieldFormat.FIELD_ORDER, FieldFormat.F_WKG);
    Test.assertEqual(FieldFormat.FIELD_ORDER[i + 1], FieldFormat.F_WORK);
    Test.assertEqual(FieldFormat.FIELD_ORDER[i + 2], FieldFormat.F_TSS);
    return true;
}

(:test)
function wkgFormat(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.wkg(250, 70000), "3.6");
    Test.assertEqual(FieldFormat.wkg(0, 70000), "0.0");
    Test.assertEqual(FieldFormat.wkg(null, 70000), "n/a");
    Test.assertEqual(FieldFormat.wkg(250, null), "n/a");
    Test.assertEqual(FieldFormat.wkg(250, 0), "n/a");
    return true;
}

(:test)
function gearFormat(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.gear(52, 13, 2, 7, 2), "52/13");
    Test.assertEqual(FieldFormat.gear(null, null, 2, 7, 2), "2-7");
    Test.assertEqual(FieldFormat.gear(null, 11, null, 9, 1), "11");
    Test.assertEqual(FieldFormat.gear(null, null, null, 9, 1), "9");
    Test.assertEqual(FieldFormat.gear(52, null, 2, 7, 2), "2-7");
    Test.assertEqual(FieldFormat.gear(0, 0, 2, 7, 2), "2-7");
    Test.assertEqual(FieldFormat.gear(0, 0, 0, 0, 0), "n/a");
    Test.assertEqual(FieldFormat.gear(null, null, null, null, null), "n/a");
    // 1x drivetrain that does not report a front derailleur count.
    Test.assertEqual(FieldFormat.gear(null, 13, null, 7, null), "13");
    Test.assertEqual(FieldFormat.gear(null, 0, null, 9, 1), "9");
    Test.assertEqual(FieldFormat.gear(0, 13, 0, 7, 0), "13");
    return true;
}

(:test)
function batteryFormat(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.battery(87.6), "88");
    Test.assertEqual(FieldFormat.battery(100.4), "100");
    Test.assertEqual(FieldFormat.battery(-1.0), "0");
    Test.assertEqual(FieldFormat.battery(null), "n/a");
    return true;
}

(:test)
function sunsetNeedsALocation(logger as Logger) as Boolean {
    Test.assert(Sunset.at(null, Time.now()) == null);
    return true;
}

(:test)
function fieldTitlePairs(logger as Logger) as Boolean {
    var units = [Units.UNIT_KMH, Units.UNIT_MPH, Units.UNIT_MS, Units.UNIT_KN] as Array<Number>;
    var wind = ["WIND KPH", "WIND MPH", "WIND M/S", "WIND KT"] as Array<String>;
    for (var i = 0; i < units.size(); i++) {
        var dist = i % 2 == 0;
        var elev = i < 2;
        var u = units[i];
        Test.assertEqual(FieldFormat.labelLong(FieldFormat.F_WIND, dist, elev, u), wind[i]);
        Test.assertEqual(FieldFormat.labelLong(FieldFormat.F_SPEED, dist, elev, u), dist ? "KPH" : "MPH");
        Test.assertEqual(FieldFormat.labelLong(FieldFormat.F_ASCENT, dist, elev, u), elev ? "ASCENT M" : "ASCENT FT");
        var seen = {} as Dictionary<String, Number>;
        for (var code = 0; code < FieldFormat.F_COUNT; code++) {
            var title = FieldFormat.labelLong(code, dist, elev, u);
            var brief = FieldFormat.label(code, dist, elev, u);
            if (code == FieldFormat.F_NONE) {
                Test.assertEqual(title, "");
                Test.assertEqual(brief, "");
                continue;
            }
            Test.assert(brief.length() > 0 && title.length() >= brief.length());
            Test.assert(!seen.hasKey(title) && !seen.hasKey(brief));
            seen[title] = code;
            seen[brief] = code;
        }
    }
    return true;
}
