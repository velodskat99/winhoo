# WahooWind v2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** WahooWind v2 adds the following:
- Two pages in one field, switched by a tap.
- The cell count comes only from settings.
- Cells styled like MyGahoo: capital labels at the top right, big right-aligned digits with raised decimals, and n/a when there is no data.
- Eight new fields: lap time, lap power, lap HR, NP, W/kg, sunset, Edge battery and gear.
- A north-up wind arrow before the rider first moves.

**Architecture:**
- Pure, unit-tested logic lives in small units:
  - `FieldFormat`: codes, labels, templates, formats.
  - `LapStats` and `NpCalc` in Metrics.mc.
  - `BigDigits`: new glyphs and raised decimals.
  - `Pages`: which page is shown, taps, settings changes.
  - `WindCellMode`.
- `ZoomPageView` holds both pages' settings and feeds the calculators from `compute()` and the timer callbacks. It draws the current page. Big digits are still returned as specs and drawn at the top level of `onUpdate`.
- Settings:
  - Page 1 keeps its keys.
  - Page 2 adds `p2level` and `p2field1`–`p2field9`.
  - The on-device menu gets one submenu per page.

**Tech Stack:**
- Monkey C, Connect IQ SDK 9.3.0.
- Tests: `monkeyc --unit-test` + `monkeydo -t`.
- Java 11+ for `tools/GenDigits.java`.
- Python 3 + Pillow, scratchpad only, for the font sample sheet.

**Spec:** docs/wahoowind-v2-design.md (user-approved 2026-12-08)

## Global Constraints

- **Products:** edge1040, edge1050, edge1060, edge540, edge840, edge550, edge850, edge1030plus.
  - 540 and 550 have no touch screen.
  - `minApiLevel` is 3.2.0. Anything newer needs a `has` check (`Weather.getSunset` is API 3.3.0).
- **Stack:** the Edge VM stack is small.
  - Polygon digits are drawn only from the top level of `ZoomPageView.onUpdate`, from a returned spec `[x, y, text, h, fg, bg]`.
  - Edge 1030 Plus allows at most 9 method arguments.
- **Memory:** measure the peak on all 8 models and keep at least 15 % free: peak ≤ 85 % of `System.getSystemStats().totalMemory`. For example, 108,310 B of 127,424 B. In v1, the 1030 Plus wind page used 77,496 B.
- **Settings compatibility:** page 1 keeps `level`, `field1`–`field9` and field codes 0–14. New codes are 15–22.
- **Fonts:**
  - Only OFL- or Apache-licensed fonts. The licence file goes next to the font in `tools/fonts/`.
  - No MyGahoo or Wahoo code, graphics or font files.
- **Downloads:** ask the user before downloading anything (filename, source, size). Put each download in its own new, empty scratchpad folder.
- **Unchanged:** `shared/`, `datafield/`, `zoompage/source/WindPage.mc` and the weather fetching.
- **Text:**
  - Cell labels are English capitals in every language.
  - Settings menus keep the translated full names.
  - No data shows `n/a`.
- **Name:** WahooWind is a working name. No "Wahoo" in store text.
- **Location:** only the ~1 km rounded position (`Storage "loc"`) ever leaves the device.
- **Simulator screenshots:** use the computer-use background tools (`app_screenshot` and similar) on the Connect IQ simulator, never full-screen control. Mask device serial numbers in anything shown or saved.
- **Simulator loading:** the simulator only loads `.prg` files from inside the project folder. One loaded from the scratchpad or `/private/tmp` hangs on the blue triangle (docs/development-notes.zh-TW.md).
- **Done:** every code task ends with T and B passing (below).
- **No git:** the project is not a git repository, so there are no commit steps.

### Commands (run from the project root)

**T, unit tests.**
- Restart the simulator before every run: quit ConnectIQ, run `open "$SDK/bin/ConnectIQ.app"`, and wait for its window. A run that hangs means the simulator wasn't restarted.

```bash
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
(cd zoompage && "$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/WahooWindTest.prg -y ../developer_key.der --unit-test -w && perl -e 'alarm shift; exec @ARGV' 120 "$SDK/bin/monkeydo" "$PWD/bin/WahooWindTest.prg" edge1040 -t)
```

- **Pass:** no `WARNING` lines, and the output contains `PASSED`. monkeydo exits with code 1 even when all tests pass.
- **Expected red:** `BUILD FAILED` with an undefined symbol, or a named test `FAILED`.

**B, release builds for all 8 models.**

```bash
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
(cd zoompage && for d in edge1040 edge1050 edge1060 edge540 edge840 edge550 edge850 edge1030plus; do "$SDK/bin/monkeyc" -f monkey.jungle -d $d -o bin/WahooWind-$d.prg -y ../developer_key.der -w 2>&1 | grep -E "WARNING|ERROR|BUILD" | sed "s/^/$d: /"; done)
```

- **Pass:** 8 × `BUILD SUCCESSFUL`, and no `WARNING` or `ERROR`.

## Review Focus

1. **Long or very hard rides.** NP's running sums must not overflow 32-bit numbers or lose Float precision. Test `npNoOverflowAtHighPower` (Task 2).
2. **New activity while the field stays loaded.** The rider saves the activity (`onTimerReset`) and starts another. Lap time, lap averages and NP must all start from zero. Test `resetClearsLapAndNp` (Task 2).
3. **Lap at an odd moment.** Lap is pressed before the field's first sample, or while the timer is stopped or paused. There must be no crash, and lap time counts only running time from that moment. Test `lapWhileStoppedOrBeforeFirstSample` (Task 2).
4. **A value wider than its cell's template**, such as a lap over an hour ("1:02:05"). Right-aligned digits grow leftwards, so they must shrink to fit instead of spilling into the neighbouring cell. Test `fitToShrinksWideValues` (Task 3); Task 8 uses `fitTo`.
5. **Gear sensors that report 0 instead of null, and 1× drivetrains.** Show the index form or n/a, never "0/0". Asserts in `gearFormat` (Task 1).

---

### Task 1: Field codes, labels and formats

**Files:**
- Modify: `zoompage/source/FieldFormat.mc`
- Create: `zoompage/source/tests/FieldTests.mc`
- Modify: `zoompage/source/tests/ZoomTests.mc`: in `timerFormat` and `valueFormats`, change the expected `"--"` to `"n/a"`.

**Interfaces:**
- Produces (module `FieldFormat`):
  - Enum values `F_LAP_TIME = 15`, `F_LAP_POWER = 16`, `F_LAP_HR = 17`, `F_NP = 18`, `F_WKG = 19`, `F_SUNSET = 20`, `F_BATTERY = 21`, `F_GEAR = 22`, and `const F_COUNT = 23`. Codes 0–14 are unchanged.
  - `const NO_DATA = "n/a"`.
  - `const DEFAULT_FIELDS_P2 = [F_LAP_POWER, F_LAP_TIME, F_LAP_HR, F_NP, F_WKG, F_GEAR, F_SUNSET, F_BATTERY, F_CLOCK]`.
  - `const FIELD_ORDER = [F_SPEED, F_POWER3S, F_HR, F_CADENCE, F_GRADE, F_GEAR, F_WIND, F_AVG_SPEED, F_AVG_POWER, F_AVG_HR, F_LAP_TIME, F_LAP_POWER, F_LAP_HR, F_NP, F_WKG, F_TIMER, F_DISTANCE, F_CLOCK, F_SUNSET, F_ASCENT, F_ALTITUDE, F_BATTERY, F_NONE]`. This is the menu order by category: live, average, lap, training, time and distance, other, blank.
  - `label(code as Number, metricDist as Boolean, metricElev as Boolean, windUnit as Number) as String`, per the table below.
  - `template(code)` gains: F_LAP_TIME `"88:88"`, F_LAP_POWER `"888"`, F_LAP_HR `"188"`, F_NP `"888"`, F_WKG `"8.8"`, F_SUNSET `"88:88"`, F_BATTERY `"888"`, F_GEAR `"88/88"`.
    - Lap time uses m:ss because that is its widest normal value. A lap over an hour shrinks to fit (Task 8).
  - `wkg(watts as Number or Null, weightG as Number or Null) as String`:
    - Returns watts ÷ (weightG / 1000) with `"%.1f"`.
    - Returns n/a when either is null or weightG ≤ 0.
  - `gear(fSize, rSize, fIdx, rIdx, fMax)` (each `Number or Null`) `as String`:
    - A value ≤ 0 counts as missing. "Single" means `fMax == 1`.
    - Teeth form when rSize is known and (single or fSize known): single → `"13"`, otherwise `"52/13"`.
    - Otherwise, index form when rIdx is known and (single or fIdx known): single → `"7"`, otherwise `"2-7"`.
    - Otherwise n/a.
  - `battery(pct as Float or Null) as String`: rounded and clamped to 0–100; n/a for null.
  - `unit()` stays until Task 8 removes it.

| code | label (metric / statute) |
|---|---|
| F_SPEED | KPH / MPH (metricDist) |
| F_AVG_SPEED | AVG KPH / AVG MPH |
| F_POWER3S | W 3S |
| F_AVG_POWER | AVG W |
| F_HR | BPM |
| F_AVG_HR | AVG BPM |
| F_CADENCE | RPM |
| F_DISTANCE | KM / MI |
| F_TIMER | TIME |
| F_ASCENT | ASC M / ASC FT (metricElev) |
| F_GRADE | GRADE % |
| F_ALTITUDE | ALT M / ALT FT (metricElev) |
| F_CLOCK | CLOCK |
| F_WIND | WIND KPH / WIND MPH / WIND M/S / WIND KT (windUnit `Units.UNIT_KMH` / `UNIT_MPH` / `UNIT_MS` / `UNIT_KN`) |
| F_LAP_TIME | LAP T. |
| F_LAP_POWER | LAP W |
| F_LAP_HR | LAP BPM |
| F_NP | NP |
| F_WKG | W/KG |
| F_SUNSET | SUNSET |
| F_BATTERY | BATT % |
| F_GEAR | GEAR |
| F_NONE | "" |

- [ ] **Step 1: Write the failing tests in `FieldTests.mc`.** Also change the three `"--"` expectations in `ZoomTests.mc` (`timerFormat`, `valueFormats`) to `"n/a"`.

```monkeyc
(:test)
function oldCodesUnchanged(logger as Logger) as Boolean {
    Test.assertEqual(FieldFormat.F_SPEED, 0);
    Test.assertEqual(FieldFormat.F_WIND, 13);
    Test.assertEqual(FieldFormat.F_NONE, 14);
    Test.assertEqual(FieldFormat.DEFAULT_FIELDS[2], FieldFormat.F_WIND);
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
    var want = [16, 15, 17, 18, 19, 22, 20, 21, 12];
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
    return true;
}

(:test)
function newFieldLabelsAndTemplates(logger as Logger) as Boolean {
    var codes = [15, 16, 17, 18, 19, 20, 21, 22];
    var labels = ["LAP T.", "LAP W", "LAP BPM", "NP", "W/KG", "SUNSET", "BATT %", "GEAR"];
    var templates = ["88:88", "888", "188", "888", "8.8", "88:88", "888", "88/88"];
    for (var i = 0; i < codes.size(); i++) {
        Test.assertEqual(FieldFormat.label(codes[i], true, true, Units.UNIT_KMH), labels[i]);
        Test.assertEqual(FieldFormat.template(codes[i]), templates[i]);
    }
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
    Test.assertEqual(FieldFormat.gear(0, 0, 2, 7, 2), "2-7");      // review focus 5
    Test.assertEqual(FieldFormat.gear(0, 0, 0, 0, 0), "n/a");      // review focus 5
    Test.assertEqual(FieldFormat.gear(null, null, null, null, null), "n/a");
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
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (undefined `F_COUNT`, `label`, `wkg`, …).
- [ ] **Step 3: Implement it in `FieldFormat.mc`, including the new `NO_DATA`.** Until Task 3 adds the glyphs, n/a draws in the system font. That's expected.
- [ ] **Step 4: Run T, then B.** Expected: both pass.

### Task 2: Lap and NP calculators

**Files:**
- Modify: `zoompage/source/Metrics.mc`
- Create: `zoompage/source/tests/LapTests.mc`

**Interfaces (produces):**
- `class LapStats`:
  - `sample(timerMs as Number or Null, running as Boolean, watts as Number or Null, hr as Number or Null) as Void`
    - Called once per `compute()`.
    - The first call with a non-null `timerMs` after construction or `reset()` sets the lap start to it.
    - Only while `running`: adds watts and hr to the lap sums when they are not null. Zero counts.
  - `lap(timerMs as Number or Null) as Void`
    - Starts a new lap at `timerMs` and clears the sums.
    - When `timerMs` is null, uses the last sampled timer value. If there is none, the next sample sets the start.
  - `reset() as Void`: clears the lap start and the sums.
  - `timeMs(timerMs as Number or Null) as Number or Null`: `timerMs - start`, at least 0. Null when either is unknown.
  - `avgPower() as Number or Null`, `avgHr() as Number or Null`: rounded mean (halves up); null without samples.
- `class NpCalc`:
  - `sample(running as Boolean, watts as Number or Null) as Void`
    - Only when running and watts is not null: pushes into a 30-sample window.
    - From the 30th sample on, adds (window mean)⁴ to the sum and counts it.
  - `value() as Number or Null`: rounded `Math.sqrt(Math.sqrt(sum / count))`; null while count is 0.
  - `reset() as Void`.
  - The sum is a `Double`, and so is the window mean before it is raised to the 4th power: 2000⁴ = 1.6e13 doesn't fit in a Number, and a Float keeps only about 7 digits.

- [ ] **Step 1: Write the failing tests in `LapTests.mc`.**

```monkeyc
(:test)
function lapAveragesCountZerosSkipNulls(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, 200, 150);
    s.sample(1000, true, 0, null);
    s.sample(2000, true, null, 160);
    s.sample(3000, true, 100, null);
    Test.assertEqual(s.avgPower(), 100);
    Test.assertEqual(s.avgHr(), 155);
    return true;
}

(:test)
function lapIgnoresStoppedTimer(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, 300, 140);
    s.sample(1000, false, 0, 90);
    Test.assertEqual(s.avgPower(), 300);
    Test.assertEqual(s.avgHr(), 140);
    Test.assertEqual(s.timeMs(1000), 1000);
    return true;
}

(:test)
function lapStartsNewLap(logger as Logger) as Boolean {
    var s = new LapStats();
    for (var t = 0; t < 10; t++) { s.sample(t * 1000, true, 300, null); }
    s.lap(10000);
    s.sample(10000, true, 100, null);
    s.sample(11000, true, 100, null);
    Test.assertEqual(s.avgPower(), 100);
    Test.assertEqual(s.timeMs(25000), 15000);
    return true;
}

(:test)
function lapPowerNullWithoutReadings(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, null, null);
    s.sample(1000, true, null, null);
    Test.assert(s.avgPower() == null);
    Test.assert(s.avgHr() == null);
    return true;
}

//! Review focus 3.
(:test)
function lapWhileStoppedOrBeforeFirstSample(logger as Logger) as Boolean {
    var s = new LapStats();
    s.lap(null);
    s.sample(5000, true, 100, null);
    Test.assertEqual(s.timeMs(8000), 3000);
    s.sample(9000, false, null, null);
    s.lap(9000);
    Test.assertEqual(s.timeMs(9000), 0);
    Test.assert(s.avgPower() == null);
    return true;
}

//! Review focus 2.
(:test)
function resetClearsLapAndNp(logger as Logger) as Boolean {
    var s = new LapStats();
    var np = new NpCalc();
    for (var t = 0; t < 40; t++) { s.sample(t * 1000, true, 250, 150); np.sample(true, 250); }
    s.reset();
    np.reset();
    Test.assert(s.timeMs(0) == null);
    Test.assert(s.avgPower() == null);
    Test.assert(np.value() == null);
    s.sample(0, false, null, null);
    Test.assertEqual(s.timeMs(0), 0);
    return true;
}

(:test)
function npOfSteadyPowerIsThatPower(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 60; i++) { np.sample(true, 200); }
    Test.assertEqual(np.value(), 200);
    return true;
}

(:test)
function npNeeds30Samples(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 29; i++) { np.sample(true, 200); }
    np.sample(true, null);
    np.sample(false, 200);
    Test.assert(np.value() == null);
    np.sample(true, 200);
    Test.assertEqual(np.value(), 200);
    return true;
}

(:test)
function npWeighsSurges(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 30; i++) { np.sample(true, 100); }
    for (var j = 0; j < 30; j++) { np.sample(true, 300); }
    var v = np.value() as Number;
    Test.assert(v > 200 && v < 300);
    return true;
}

//! Review focus 1.
(:test)
function npNoOverflowAtHighPower(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 600; i++) { np.sample(true, 2000); }
    Test.assertEqual(np.value(), 2000);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`LapStats`, `NpCalc` undefined).
- [ ] **Step 3: Implement both classes in `Metrics.mc`.**
- [ ] **Step 4: Run T, then B.** Expected: both pass.

### Task 3: New glyphs and raised decimals

**Files:**
- Modify: `tools/GenDigits.java`
- Regenerate: `zoompage/source/DigitGlyphs.mc`, still from Barlow Condensed Bold. Task 10 may change the font.
- Modify: `zoompage/source/BigDigits.mc`
- Modify: `zoompage/source/tests/BigDigitsTests.mc`

**Interfaces (produces):**
- `DigitGlyphs.CHARS = "0123456789.:-/na%"`: 17 glyphs. `OUTER`, `HOLES` and `ADVANCE` each have 17 entries.
- `BigDigits.glyphIndex`: '/' → 13, 'n' → 14, 'a' → 15, '%' → 16. Indices 0–12 are unchanged.
- `BigDigits.FRACTION_PCT = 60`:
  - Characters after '.' are drawn at 60 % of the cap height, with their tops level with the integer digits.
  - The '.' itself is not drawn and has no width.
  - `units`, `width`, `heightForWidth`, `fitHeight` and `draw` all follow this rule, so "35.5" draws as 35⁵.
  - Implement it inside the existing loops by switching the scale at '.'. Add no extra call depth under `draw`.
  - In `units`, sum the advances after '.', then apply `* FRACTION_PCT / 100` once.
- `BigDigits.fitTo(text as String, h as Number, maxW as Number) as Number`: returns `h`, or the largest height at which `text` fits in `maxW` when it is wider.

**GenDigits changes:**
- Use the new CHARS. Only the ten digits are made tabular.
- Take an optional third argument, the cap height (default 250). It is written to `DigitGlyphs.CAP`, which BigDigits already reads.
- If a non-digit glyph would fall outside 0..255 (a '/' that dips below the baseline, for example), scale it uniformly and shift it so its box spans exactly 0..CAP. Scale x about the glyph's horizontal centre and keep its advance. Glyphs inside 0..255 stay as they are; today's round digits already reach about 254 below the baseline.
- After that step, exit with an error naming the glyph if any point would still fall outside 0..255. Today `pack` clamps such points silently. A font that hits this error needs a lower cap height argument.
- Write CHARS into the generated comments instead of the fixed "0123456789.:-".

- [ ] **Step 1: Update `BigDigitsTests.mc`.** Replace `allThirteenGlyphsPresent` with `allGlyphsPresent` and add two tests.

```monkeyc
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
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`fitTo` undefined).
- [ ] **Step 3: Change GenDigits and regenerate.**

```bash
java -Djava.awt.headless=true tools/GenDigits.java tools/fonts/BarlowCondensed-Bold.ttf zoompage/source/DigitGlyphs.mc
```

Expected: one line per glyph (17 lines), "max points per contour" ≤ 60, and no error. Then make the BigDigits changes.
- [ ] **Step 4: Run T, then B.** Expected: both pass. The existing `widthScalesWithHeight` and `fitHeightKeepsMargins` still pass unchanged.

### Task 4: Page logic

**Files:**
- Create: `zoompage/source/Pages.mc`
- Create: `zoompage/source/tests/PagesTests.mc`

**Interfaces (produces), module `Pages`:**
- `const OFF = 7`: the `p2level` value for "page 2 off". ZoomLayout levels are 1–6, and `ZoomLayout.WIND_PAGE` is 0.
- `const DEFAULT_P2_LEVEL = 5` (7 cells) and `const HINT_MS = 2000`.
- `twoPages(p2Level as Number, touch as Boolean) as Boolean`: `touch && p2Level != OFF`.
- `levelOf(page as Number, p1Level as Number, p2Level as Number) as Number`.
- `hasWind(fields as Array<Number>, level as Number) as Boolean`: whether a wind cell is among the first `ZoomLayout.cellCount(level)` fields. Returns false for `WIND_PAGE` and for `OFF`. Check these two explicitly, because `cellCount` clamps.
- `tap(page as Number, windOpen as Boolean, hitWind as Boolean, level as Number, p2Level as Number, touch as Boolean) as [Number, Boolean, Boolean]`
  - Returns `[page, windOpen, switched]`. `level` is the current page's level.
  - The first rule that matches wins:
    1. No touch → unchanged.
    2. `level == WIND_PAGE` → the other page if `twoPages`; the overlay is closed.
    3. `windOpen` → close it; same page.
    4. `hitWind` → open it; same page.
    5. Otherwise → the other page if `twoPages`, else unchanged.
  - `switched` is true only when the page changed.
- `settle(page as Number, windOpen as Boolean, level as Number, hasWind as Boolean, p2Level as Number, touch as Boolean) as [Number, Boolean]`
  - Used after a settings change. `level` and `hasWind` describe the current page under the new settings.
  - Page 2 is shown but `twoPages` is false (page 2 turned off, or no touch screen) → `[1, false]`.
  - Otherwise → `[page, windOpen && level != WIND_PAGE && hasWind]`.

- [ ] **Step 1: Write the failing tests in `PagesTests.mc`.**

```monkeyc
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
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`Pages` undefined).
- [ ] **Step 3: Implement `Pages.mc`.**
- [ ] **Step 4: Run T, then B.** Expected: both pass.

### Task 5: Settings for two pages and the new fields

**Files:**
- Modify: `zoompage/resources/settings/properties.xml`, `zoompage/resources/settings/settings.xml`
- Modify: `zoompage/resources/strings/strings.xml`, `zoompage/resources-zht/strings/strings.xml`
- Modify: `zoompage/source/SettingsMenu.mc`
- Modify: `zoompage/source/tests/SettingsTests.mc`

**Interfaces:**
- Consumes: `FieldFormat.FIELD_ORDER`, `DEFAULT_FIELDS`, `DEFAULT_FIELDS_P2` and the `F_*` codes (Task 1); `Pages.OFF` and `Pages.DEFAULT_P2_LEVEL` (Task 4); `ZoomLayout.DEFAULT_LEVEL`.
- Produces:
  - Properties: `p2level` (number, 5) and `p2field1`–`p2field9` (numbers 16, 15, 17, 18, 19, 22, 20, 21, 12, the same as `DEFAULT_FIELDS_P2`).
  - `SettingChoices.P2_LEVEL_VALUES = [1, 2, 3, 4, 5, 6, 0, 7]`: the cell counts, then the wind page, then off.
  - `SettingChoices.fieldKey(page as Number, cell as Number) as String`: `"field3"`, `"p2field3"`.
  - `SettingChoices.parseFieldKey(key as String) as [Number, Number] or Null`: `[page, cell]` for field keys; null for any other key.
  - `SettingChoices.defaultField(page as Number, cell as Number) as Number`.
  - `SettingsUi.choices(key)`:
    - Any field key → [the labels of FIELD_ORDER, FIELD_ORDER].
    - `"p2level"` → [Level1–Level6, LevelWind, LevelOff] with `P2_LEVEL_VALUES`.
    - Other keys work as they do now.
  - `SettingsUi.current(key)`: field keys default to `defaultField`; `"p2level"` defaults to `DEFAULT_P2_LEVEL`. This replaces the old `key.find("field") == 0` test.
  - `class PageMenu extends WatchUi.Menu2` with `initialize(page as Number)`:
    - Title: MenuPage1 or MenuPage2.
    - Items: MenuLevel (key `level` or `p2level`), then SetField1–SetField9 (keys from `fieldKey`).
  - `class PageMenuDelegate extends WatchUi.Menu2InputDelegate` with `initialize(page as Number, parent as WatchUi.MenuItem)`:
    - `onSelect` opens the choice list.
    - `onBack` sets the parent's sub-label to the page's level label, then pops.
  - `SettingsMenu` top items, in order:
    - `"page1"`.
    - `"page2"`, only when `System.getDeviceSettings().isTouchScreen`.
    - bar, zoneFill, ftp and windStyle, as now.
    - Each page item's sub-label is its level label, for example 5 格 or 關閉.
  - `SettingsDelegate.onSelect`: `"page1"` / `"page2"` → push `PageMenu` with `PageMenuDelegate`.

**Strings:**

| id | eng | zht |
|---|---|---|
| FLapTime | Lap time | 圈時間 |
| FLapPower | Lap power | 圈功率 |
| FLapHr | Lap HR | 圈心率 |
| FNp | Normalized power | 標準化功率 NP |
| FWkg | Power to weight | 功率體重比 W/kg |
| FSunset | Sunset | 日落 |
| FBattery | Edge battery | 碼錶電量 |
| FGear | Gear | 檔位 |
| MenuPage1 | Page 1 | 第 1 頁 |
| MenuPage2 | Page 2 | 第 2 頁 |
| LevelOff | Off | 關閉 |
| SetLevel (changed) | Page 1 cells | 第 1 頁格數 |
| SetP2Level | Page 2 cells (touch Edges) | 第 2 頁格數（觸控機型） |
| SetP2Field1 … SetP2Field9 | Page 2 cell 1 … 9 | 第 2 頁第 1 格 … 第 9 格 |

**settings.xml (phone settings, for a later store release):**
- The 18 field settings (field1–9 and p2field1–9) list the 23 entries in FIELD_ORDER.
- String ids by code:

| codes | string ids |
|---|---|
| 0–7 | FSpeed, FAvgSpeed, FPower, FAvgPower, FHr, FAvgHr, FCadence, FDistance |
| 8–14 | FTimer, FAscent, FGrade, FAltitude, FClock, FWind, FNone |
| 15–22 | FLapTime, FLapPower, FLapHr, FNp, FWkg, FSunset, FBattery, FGear |

- Generate the 18 blocks with a throwaway scratchpad script, not by hand.
- Setting order: field1–9, level, p2field1–9 (titles SetP2Field1–9), p2level (entries 1–6, then 0 LevelWind, then 7 LevelOff), then bar, zoneFill, ftp, windStyle.
- One settings.xml covers all models. The page-2 titles say "touch Edges"; 540 and 550 ignore those values.

- [ ] **Step 1: Add the failing tests to `SettingsTests.mc`.**

```monkeyc
(:test)
function p2LevelChoicesEndWithOff(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.P2_LEVEL_VALUES.size(), 8);
    Test.assertEqual(SettingChoices.P2_LEVEL_VALUES[7], Pages.OFF);
    Test.assertEqual(SettingChoices.indexOf(SettingChoices.P2_LEVEL_VALUES, ZoomLayout.WIND_PAGE), 6);
    return true;
}

(:test)
function fieldKeysForBothPages(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.fieldKey(1, 3), "field3");
    Test.assertEqual(SettingChoices.fieldKey(2, 9), "p2field9");
    var k = SettingChoices.parseFieldKey("p2field3") as [Number, Number];
    Test.assert(k[0] == 2 && k[1] == 3);
    k = SettingChoices.parseFieldKey("field9") as [Number, Number];
    Test.assert(k[0] == 1 && k[1] == 9);
    Test.assert(SettingChoices.parseFieldKey("level") == null);
    Test.assert(SettingChoices.parseFieldKey("p2level") == null);
    return true;
}

(:test)
function fieldDefaultsForBothPages(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.defaultField(1, 1), FieldFormat.F_SPEED);
    Test.assertEqual(SettingChoices.defaultField(1, 3), FieldFormat.F_WIND);
    Test.assertEqual(SettingChoices.defaultField(2, 1), FieldFormat.F_LAP_POWER);
    Test.assertEqual(SettingChoices.defaultField(2, 7), FieldFormat.F_SUNSET);
    Test.assertEqual(SettingChoices.defaultField(2, 9), FieldFormat.F_CLOCK);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED`.
- [ ] **Step 3: Implement the properties, strings, settings.xml and menu changes.** Keep the strings CellOne and Cells; Task 6 removes them.
- [ ] **Step 4: Run T, then B.** Expected: both pass.
- [ ] **Step 5: Check the menu in the edge1040 simulator.** Set the language to Chinese (Traditional), then open Settings → Trigger App Settings.
  - The top menu shows 第 1 頁 and 第 2 頁, each with its level as the sub-label.
  - 第 2 頁 › 格數 lists 1–9 格, 風紋整頁 and 關閉.
  - A field list shows the 23 names in category order.
  - Picking a value updates the sub-label.
  - Going back from 第 2 頁 updates the top item's sub-label.
  - edge540 has no 第 2 頁 item.
  - The data page still shows only page 1 until Task 6.

### Task 6: Two pages in the view

**Files:**
- Modify: `zoompage/source/ZoomPageView.mc`, `zoompage/source/ZoomPageApp.mc`
- Modify: `zoompage/source/ZoomLayout.mc`: delete `startLevel`, `levelAfterSettings`, `windPageAfterSettings` and `step`.
- Modify: both strings files: delete CellOne and Cells.
- Modify: `zoompage/source/tests/ZoomTests.mc`: delete the tests `settingsChangeKeepsTappedLevel`, `settingsOpenWindPage` and `startLevelHonoursWindPage`, and the four `ZoomLayout.step` asserts in `clampsLevelToRows`.

**Interfaces:**
- Consumes: `Pages` (Task 4); `FieldFormat.DEFAULT_FIELDS`, `DEFAULT_FIELDS_P2` and `F_COUNT` (Task 1).
- Produces (view):
  - `loadSettings()` reads both pages.
  - `applySettings()` replaces `applyLevelSetting()` and uses `Pages.settle`.
  - `needsWind()`.

**State:**
- Add `_level1`, `_level2`, `_fields1`, `_fields2`, `_page = 1`, `_windOpen = false` and `_hintUntil = 0`.
- Delete `_settingLevel`, `_appliedSettingLevel`, `_level`, `_maxLevel`, `_overlayUntil`, `_sCellOne`, `_sCells` and `drawOverlay`, plus the reads and writes of Storage `"level"`.

**loadSettings:**
- `_level1 = prop("level", ZoomLayout.DEFAULT_LEVEL, ZoomLayout.WIND_PAGE, ZoomLayout.MAX_LEVEL)`.
- `_level2 = prop("p2level", Pages.DEFAULT_P2_LEVEL, ZoomLayout.WIND_PAGE, Pages.OFF)`.
- Read the fields from `field1`–`9` and `p2field1`–`9`, clamped to codes 0..`F_COUNT - 1`.

**Start:** the field always starts on page 1 with the overlay closed.

**needsWind:** true when either holds:
- Page 1 needs it: `Pages.hasWind(_fields1, _level1) || _level1 == WIND_PAGE`.
- `Pages.twoPages(_level2, _touch)` and page 2 needs it by the same test.

**onTapAt:**
- Keep the touch and height checks, `TapFilter`, and the screen-coordinate y correction.
- `hitWind` is true when the tapped cell in `_lastCells` holds `F_WIND` on the current page.
- Apply `Pages.tap`.
- When the page switched: set `_hintUntil = now + Pages.HINT_MS` and `_lastCells = []`, so stale cells never decide the next tap.

**onUpdate:**
- Use the current page's level and fields.
- Draw the wind page when `_windOpen || level == WIND_PAGE`, as today. Otherwise draw the cells with `ZoomLayout.levelFor`, unchanged.
- The digit and font caches include the page in their key: `page * 10000000 + level * 1000000 + w * 1000 + h`.
- The page hint is drawn last, on both the cells and the wind page, while `Pages.twoPages(_level2, _touch)` and `System.getTimer() < _hintUntil`. The wind-page branch returns early today; restructure it so the hint still draws there.

**Page hint:**
- Text: "1/2" or "2/2", in `FONT_SMALL`, in the background colour.
- Box: filled with the foreground colour, rounded with radius `PAD`, at `(PAD, top + PAD)`. Size: text width + 2 × PAD by font height + PAD.

**App:** `onSettingsChanged` → `view.loadSettings(); view.applySettings(); syncBackground(view);`

- [ ] **Step 1: Delete the obsolete tests and asserts listed above.**
- [ ] **Step 2: Implement the view changes, and delete the ZoomLayout functions and strings.**
- [ ] **Step 3: Run T, then B.** Expected: both pass. There are three fewer tests than before.
- [ ] **Step 4: Check in the simulator (edge1040, Chinese).**
  - Page 1 (5 cells) → tap a non-wind cell → page 2 (7 cells) with "2/2" for about 2 s → tap → page 1 with "1/2".
  - Tap the wind cell → the wind page opens → tap → back on page 1.
  - Set page 2 to 關閉: taps outside the wind cell do nothing.
  - Set page 2 to 風紋整頁: switching to page 2 shows the wind page with "2/2", and a tap goes back to page 1.
  - On page 2, set page 2 to 關閉: the field goes back to page 1.
  - Half-page layout (Data Fields → Layout → 2 Fields): the cells shrink as before, and taps still switch pages.
  - edge540: only page 1. Changing page 1's cell count applies at once.

### Task 7: New field values

**Files:**
- Create: `zoompage/source/Sunset.mc`
- Modify: `zoompage/source/ZoomPageView.mc`
- Modify: `zoompage/source/tests/FieldTests.mc`

**Interfaces:**
- Consumes: `LapStats` and `NpCalc` (Task 2); `FieldFormat.wkg`, `gear`, `battery`, `timer`, `clock` and `integer` (Task 1).
- Produces, module `Sunset`:
  - `at(loc as Position.Location or Null, now as Time.Moment) as [Number, Number] or Null`
    - Returns today's local sunset `[hour, min]` at `loc`, from `Weather.getSunset` and `Gregorian.info(…, Time.FORMAT_SHORT)`.
    - Returns null when `loc` is null, when `!(Toybox has :Weather && Weather has :getSunset)`, or when the call returns null.
  - `storedLocation() as Position.Location or Null`: built from `Application.Storage "loc"` (`[lat, lon]` in degrees, saved by WindTracker); null when that is missing.

**View, compute():**
- `running = info.timerState == Activity.TIMER_STATE_ON`.
- `_laps.sample(info.timerTime, running, info.currentPower, info.currentHeartRate)`.
- `_np.sample(running, info.currentPower)`.
- Keep `frontDerailleurSize`, `rearDerailleurSize`, `frontDerailleurIndex`, `rearDerailleurIndex` and `frontDerailleurMax`.
- `_battery = System.getSystemStats().battery`.
- Sunset: recompute when `nowSec - _sunsetAt >= (_sunset == null ? 60 : 600)`, with `nowSec = Time.now().value()`. Use `info.currentLocation`, or `Sunset.storedLocation()` when that is null.

**View, timer callbacks:**
- `onTimerLap()`: `_laps.lap(info.timerTime)` with `info = Activity.getActivityInfo()`. When `info` is null, pass null; LapStats then uses its last sampled timer.
- Don't implement `onTimerLap2`. Only some models have it, and when it exists it replaces `onTimerLap`, so laps could be counted twice or missed.
- `onTimerReset()`: `_laps.reset(); _np.reset();`

**View, loadSettings:** `_weightG = UserProfile.getProfile().weight`, inside the existing `Toybox has :UserProfile` check.

**View, valueText:**

| field | value |
|---|---|
| F_LAP_TIME | `timer(_laps.timeMs(_timer))` |
| F_LAP_POWER | `integer(_laps.avgPower())` |
| F_LAP_HR | `integer(_laps.avgHr())` |
| F_NP | `integer(_np.value())` |
| F_WKG | `wkg(_power.value(), _weightG)` |
| F_SUNSET | `clock(h, m, _is24)`, or n/a |
| F_BATTERY | `battery(_battery)` |
| F_GEAR | `gear(fSize, rSize, fIdx, rIdx, fMax)` |

- [ ] **Step 1: Add the failing test to `FieldTests.mc`.**

```monkeyc
(:test)
function sunsetNeedsALocation(logger as Logger) as Boolean {
    Test.assert(Sunset.at(null, Time.now()) == null);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`Sunset` undefined).
- [ ] **Step 3: Implement `Sunset.mc` and the view changes.**
- [ ] **Step 4: Run T, then B.** Expected: both pass.
- [ ] **Step 5: Check in the simulator (edge1040, page 2 at its defaults).**
  - Set Position to 24.8066, 120.9686. Start Activity Data playback and press Start.
  - LAP T. counts up. LAP W, LAP BPM and NP fill in; NP appears after 30 s.
  - If the simulator's activity controls offer a lap, use it: LAP T. returns to 0:00 and the averages restart.
  - SUNSET shows a time and BATT % shows a number. GEAR shows n/a, because the simulator has no gears.
  - Stop, then save or discard: the lap values and NP clear.

### Task 8: MyGahoo-style cells

**Files:**
- Modify: `zoompage/source/ZoomPageView.mc`
- Modify: `zoompage/source/FieldFormat.mc`: delete `unit()`.
- Modify: `zoompage/source/ZoomLayout.mc`: add `labelFont`.
- Modify: `zoompage/source/tests/ZoomTests.mc`. Add `import Toybox.Graphics;` if it is missing.

**Interfaces:**
- Consumes: `FieldFormat.label`, `template` and `NO_DATA` (Task 1), and `BigDigits.fitTo` plus the raised decimals (Task 3).
- Produces: `ZoomLayout.labelFont(ch as Number) as Graphics.FontDefinition`: `FONT_TINY` when `ch >= 150`, otherwise `FONT_XTINY`.
  - These are v1's label sizes, so the digit sizes approved on 2026-12-06 don't shrink.
  - Task 9 uses it for the wind cell, and Task 10 may change the fonts.

**Label:**
- Text: `FieldFormat.label(code, _metricDist, _metricElev, _windUnit)`, right-justified at `(x + cw - PAD, y + 2)`.
- Font: `ZoomLayout.labelFont(ch)`.
- Delete the `_labels` array. The F* strings stay for the settings menu.
- The wind cell's label argument in `onUpdate` (now `_labels[code] + " " + Units.label(_windUnit)`) becomes `FieldFormat.label(FieldFormat.F_WIND, _metricDist, _metricElev, _windUnit)`.

**Digits:**
- One height per cell, cached as now.
  - Compute it as `BigDigits.fitHeight(widest, cw, ch - labelH - 4)`, the same free height as today.
  - `widest` is the wider (by `BigDigits.units`) of `FieldFormat.template(code)` and `NO_DATA`, so n/a and the values share one size.
  - Then apply `BigDigits.fitTo(value, h, BigDigits.innerWidth(cw))`.
- Spec: `[x + cw - BigDigits.sideMargin(cw) - BigDigits.width(value, h), y + ch - bottom - h, value, h, fg, bg]`, with `bottom = max(4, ch / 25)`.
- System-font fallback: pick the font the same way as now. Draw it right-justified at `x + cw - sideMargin`, with the text top at `y + ch - bottom - Graphics.getFontAscent(font)`.

**Unchanged:** zone fill.

**Grid:**
- Horizontal rules only; no vertical lines.
- For each cell not in the first row, draw a line along its top edge.
- Inset that line by `PAD` on any side where it meets the other cell of its row: on the left when `x > 0`, on the right when `x + w < field width`.

- [ ] **Step 1: Add the failing test to `ZoomTests.mc`.**

```monkeyc
(:test)
function labelFontBySize(logger as Logger) as Boolean {
    Test.assertEqual(ZoomLayout.labelFont(150), Graphics.FONT_TINY);
    Test.assertEqual(ZoomLayout.labelFont(149), Graphics.FONT_XTINY);
    Test.assertEqual(ZoomLayout.labelFont(60), Graphics.FONT_XTINY);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`labelFont` undefined).
- [ ] **Step 3: Add `labelFont`, make the cell changes and delete `FieldFormat.unit`.**
- [ ] **Step 4: Run T, then B.** Expected: both pass.
- [ ] **Step 5: Compare simulator screenshots with the reference photo of the other app (not included in this repo).**
  - Shots:
    - edge1040, page 2 at 7 cells: once without data (n/a everywhere) and once with playback data.
    - edge1050 at 9 cells.
    - Night mode.
  - Check each shot for:
    - n/a is the same size as the digits.
    - Speed shows as 35⁵.
    - Labels sit at the top right, and digits at the bottom right.
    - Nothing overlaps the neighbouring cell.
    - There are no vertical lines.

### Task 9: Wind cell: label, n/a and the north-up arrow

**Files:**
- Modify: `zoompage/source/WindCell.mc`
- Create: `zoompage/source/tests/WindCellTests.mc`

**Interfaces (produces):**
- `module WindCellMode`:
  - `const NONE = 0`, `SPEED = 1`, `NORTH = 2`, `RELATIVE = 3`.
  - `of(reading as WindReading or Null, heading as Float or Null) as Number`: reading null → NONE; `reading.dir` null → SPEED; heading null → NORTH; otherwise RELATIVE.
- `WindCell.draw` by mode:
  - **NONE:** the label, plus `FieldFormat.NO_DATA` as the number.
  - **SPEED:** as today (wind speed only).
  - **NORTH:**
    - No extra line, even when the cell spans its row: that line's components need a heading.
    - The vane's size and position follow `layout`'s rules (`_r`, `_reach`, `_cy`; centre x `c[0] + PAD + 2 + _reach`). Split those lines out of `layout` so both modes use them.
    - Draw the ring (pen width 3 when `_r >= 30`, else 2) and the wind-from triangle `WindVane.trianglePoints(cx, _cy, _r, dir, WindVane.triangleSize(_r))`, both in `_fg`, with `dir` = `reading.dir` as a Float. Don't call `WindVane.draw`: it always draws the rider chevron.
    - Draw a small "N" (`FONT_XTINY`, `_fg`) centred above the ring. Shrink the ring in this mode if needed so the N clears the label and the ring.
    - Number: the wind speed, `Units.text(reading.spdKmh, _unit)`, with no 逆/順/側 word.
      - It goes where RELATIVE mode starts the word: `numberSpec(dc, [tx, _ay, room, _mainH], num, digitTarget(c[2], _mainH), false)`.
      - `tx = c[0] + PAD + 2 + 2 * _reach + 8`.
      - `room = c[2] - (PAD + 2 + 2 * _reach + 8 + BigDigits.sideMargin(c[2]))`.
    - With the blue-streaks style, the cell keeps its blue background but draws no streaks, because streaks need a heading.
  - **RELATIVE:** unchanged.
- Stale data is grey, as today, in the NORTH mode too.
- Label:
  - Font: `ZoomLayout.labelFont(c[3])` (Task 8), the same sizes as today.
  - Right-justified at the top right (`c[0] + c[2] - PAD`).
- In the SPEED and RELATIVE modes, the vane, the word and the number keep their v1 positions. The wind cell is not a plain value cell.

- [ ] **Step 1: Write the failing test in `WindCellTests.mc`.**

```monkeyc
(:test)
function windCellModes(logger as Logger) as Boolean {
    var withDir = new WindReading("om", 0, 270, 15.0, null, "Open-Meteo", false);
    var noDir = new WindReading("garmin", 0, null, 15.0, null, "Garmin", false);
    Test.assertEqual(WindCellMode.of(null, null), WindCellMode.NONE);
    Test.assertEqual(WindCellMode.of(null, 90.0), WindCellMode.NONE);
    Test.assertEqual(WindCellMode.of(noDir, null), WindCellMode.SPEED);
    Test.assertEqual(WindCellMode.of(noDir, 90.0), WindCellMode.SPEED);
    Test.assertEqual(WindCellMode.of(withDir, null), WindCellMode.NORTH);
    Test.assertEqual(WindCellMode.of(withDir, 90.0), WindCellMode.RELATIVE);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `BUILD FAILED` (`WindCellMode` undefined).
- [ ] **Step 3: Implement `WindCellMode` and the drawing changes.**
- [ ] **Step 4: Run T, then B.** Expected: both pass.
- [ ] **Step 5: Check in the simulator (edge1040).**
  - Set Position, then trigger Background Events → Temporal Event, with no Activity Data: the cell shows the north-up ring with "N" and the wind speed.
  - Start Activity Data: the relative vane appears with 逆, 順 or 側.
  - At speed 0: the relative vane stays, using the last heading.
  - Without weather data: the cell shows n/a.

### Task 10: A digit font like MyGahoo (main session; needs the user)

Don't give this task to a subagent: the user has to answer twice.

**Files:**
- Add: `tools/fonts/<chosen>.ttf` and its licence file, only if the user picks a new font.
- Regenerate: `zoompage/source/DigitGlyphs.mc`
- Modify: `zoompage/source/ZoomLayout.mc` (`labelFont`) and its test `labelFontBySize`, only if the user picks other label fonts.
- Create: `docs/screenshots/wahoowind-v2-labels.png`

- [ ] **Step 1: Choose 2–3 candidate fonts.**
  - Start with Barlow Semi Condensed Bold and Barlow Bold. They are the same DIN-like family as today's Barlow Condensed Bold, and wider, like the "n/a" in the photo.
  - Add one other static bold sans-serif under OFL or Apache: whichever looks closest to the photo and to the MyGahoo docs images (https://mygahoo.github.io/documents/page/).
  - Static TTF files only. GenDigits uses Java's `Font.createFont`, which reads a variable font's default (non-bold) instance.
  - Source: github.com/google/fonts (`ofl/<family>/`), together with that family's OFL.txt.
- [ ] **Step 2: Ask the user, in one message, for permission to download.** For each file give its name, URL, size (`curl -sIL <url>`, Content-Length) and licence. Download nothing before a yes.
- [ ] **Step 3: Download.** Put each font and its licence into its own new, empty scratchpad folder. Confirm the licence is SIL OFL 1.1 or Apache 2.0.
- [ ] **Step 4: Generate glyphs for each candidate and for today's font.** Write the output to the scratchpad, never into `zoompage/`. If a candidate hits the 0..255 error, pass a lower cap height as the third argument.
- [ ] **Step 5: Make the digit sample sheet.**
  - Use a scratchpad Python script (Pillow, run with `python3 -I`).
  - For each font, draw "120", "35.5" (drawn as 35⁵ with FRACTION_PCT 60), "100", "n/a", "52/13" and "1:23:45" from the generated polygons: outer contours black, holes white, right-aligned like the cells.
  - Put the MyGahoo photo, cropped to its screen, beside them.
  - Keep the sheet in the scratchpad; it is not committed.
- [ ] **Step 6: Make the label comparison.**
  - In the simulator (edge1040, page 2 at 7 cells), take three screenshots:
    - `labelFont` as built (`FONT_XTINY` / `FONT_TINY`).
    - `FONT_SYSTEM_XTINY` / `FONT_SYSTEM_TINY`.
    - One size bigger (`FONT_TINY` / `FONT_SMALL`). This makes the digits a little smaller; tell the user.
  - Change `labelFont` only for the shots, then put it back.
  - Put the shots side by side with the photo in `docs/screenshots/wahoowind-v2-labels.png`.
- [ ] **Step 7: Show the user both images and ask:**
  - Which digit font? Keeping Barlow Condensed Bold is an option.
  - Which labels: as built, the system fonts, one size bigger, or a bitmap font of the chosen typeface?
- [ ] **Step 8: Apply the user's choices.**
  - Copy the chosen font and its licence into `tools/fonts/`.
  - Regenerate `zoompage/source/DigitGlyphs.mc` from it.
  - Set `labelFont` to the chosen labels, and update `labelFontBySize` to match.
  - Update the README's font section: name, the copyright line from the licence, source URL, and the regeneration command.
- [ ] **Step 9: Only if the user wants a bitmap label font:** write a short follow-up plan first and get it approved. Save it as `docs/wahoowind-v2-labelfont-plan.md`, covering the BMFont generator, sizes per model, the characters, and memory. This plan doesn't build it.
- [ ] **Step 10: Run T, then B.** Expected: both pass.

### Task 11: Documents

**Files:**
- `README.md`

- [ ] **Update the README.**
  - Docs table: add `docs/wahoowind-v2-design.md` and `docs/wahoowind-v2-plan.md`.
  - WahooWind section:
    - Two pages: tap the wind cell for the wind page, anywhere else for the other page; the "1/2" hint; 540 and 550 have page 1 only.
    - The cell count comes from settings only.
    - The menu: 第 1 頁 ›, 第 2 頁 ›, and 關閉 for page 2.
    - Each field with its cell label, and n/a.
    - Lap rules: sampled at 1 Hz while the timer runs; 0 W counts; gaps are skipped; if the field loads mid-ride, laps start then; auto laps still to be confirmed on the bike.
    - NP covers the whole activity.
    - W/kg uses 3 s power and the Garmin Connect weight.
    - Sunset uses the current position, or the last saved one.
    - Gear comes from the Edge's own Di2 pairing, and shows n/a in the simulator.
    - The north-up wind arrow before the first movement.
    - The screenshot list and the test count.
  - Remove the text about tap zoom and the "N 格" overlay: the intro paragraph, the 數據頁 bullet, and the simulator notes.
  - Update the weather note:
    - Open-Meteo is queried only when a page that can be shown has a wind cell or is the wind page.
    - Page 2 counts only on touch Edges, and only while it isn't 關閉.
- [ ] **Record in the README** what changed, the test, build and memory results, and what the user still has to test on the bike.

### Task 12: Verify

- [ ] **Run T on edge1040.** All tests must pass. Note the test count.
- [ ] **Run B** for zoompage, and the same 8-model loop for `datafield/` (output `bin/WindStreaks-<model>.prg`). Expected: 16 builds, 0 warnings.
- [ ] **Save simulator screenshots** as `docs/screenshots/wahoowind-v2-*.png`:
  - edge1040:
    - Page 1 (5 cells) → page 2 (7 cells) with "2/2".
    - Page 2 at 9 cells.
    - Wind cell → wind page → back.
  - edge1050: both pages at 9 cells.
  - The settings menu: the top menu, the 第 2 頁 submenu, and the 第 2 頁格數 list with 關閉.
  - The wind cell before moving (north-up, "N") and while moving.
  - Night mode.
- [ ] **Measure memory.**
  - Make a scratch copy of `zoompage/` in the scratchpad; never change the repo for this.
    - Point the copy's `monkey.jungle` at the project's `shared/` by absolute path.
    - Build with `-o` set to `zoompage/bin/WahooWindMem-<model>.prg`: the simulator only loads `.prg` files from inside the project folder.
    - Restart the simulator before each model.
  - In the copy, make successive `onUpdate` calls cycle through page 1 → page 2 → wind page. Set both pages to 9 cells, with a wind cell on page 1.
  - Make the copy print `System.getSystemStats().usedMemory` whenever it reaches a new high.
  - Run it for 30 s on each of the 8 models.
  - **Pass:** every peak ≤ 85 % of `totalMemory`. Record the numbers in the README.
- [ ] **Offer the on-bike test.**
  - Ask the user before sending `zoompage/bin/WahooWind-edge1040.prg` to their Edge with libmtp (steps in docs/development-notes.zh-TW.md).
  - Give them the on-bike checklist from the design: page switching and the wind cell, lap data after Lap and after an auto lap, Di2 gear, sunset and battery.

Not in this plan:
- Saving lap state across field restarts (the design lists it as optional).
- A bitmap label font (Task 10, step 9).
- Renaming the app.
