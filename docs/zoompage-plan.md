# Zoom Page Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A second Connect IQ data field, Zoom Page: a full-page grid of 1/2/3/5/7/9 cells that a tap makes smaller or larger. It shares the wind code with Wind Streaks, whose small layout switches to the same wind vane.

**Architecture:** Wind code moves to `shared/`, and both `monkey.jungle` files add it with `base.sourcePath = $(base.sourcePath);../shared`. Taps arrive through an `InputDelegate` returned from `getInitialView()` as `[view, delegate]`, because `DataField` itself has no `onTap` (SDK 9.3 docs list `InputDelegate` under the Data Field runtime context). Pure logic sits in small modules tested with `(:test)`. Views only draw.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, minApiLevel 3.2.0. Tests run with `monkeyc --unit-test` and then `monkeydo <prg> <device> -t`.

**Spec:** `docs/zoompage-design.md`

**Repo note:** this is not a git repository, so there are no commit steps. Each task ends with a build and a test run instead.

## Global Constraints

- Products for both apps: edge1040, edge1050, edge1060, edge540, edge840, edge550, edge850, edge1030plus.
- Builds use `monkeyc -w`. Zero errors and zero warnings on all 8 models, for both apps.
- Launcher icons must be the exact size per device, or the compiler warns:
  - 1040 → 40
  - 1050 → 68
  - 1060 → 62
  - 540 and 840 → 35
  - 550 and 850 → 56
  - 1030plus → 36
  - Put each in `resources-<device>/drawables/launcher_icon.png`; the default jungle already includes these folders.
- Levels: `[1, 2, 3, 5, 7, 9]` cells.
  - Row patterns: `[1]`, `[1,1]`, `[1,2]`, `[1,2,2]`, `[1,2,2,2]`, `[1,2,2,2,2]`.
  - First use is level 4 (5 cells). The level is stored in `Application.Storage` as `"level"`.
- Taps: the top half of the field gives one level fewer, the bottom half one more, clamped. A tap less than 500 ms after the previous tap is ignored.
- No touch (`System.getDeviceSettings().isTouchScreen == false`, i.e. Edge 540 and 550): always use the `level` setting. A phone settings change applies the `level` setting immediately on every device.
- Field codes:
  - 0 speed, 1 avgSpeed, 2 power3s, 3 avgPower, 4 hr, 5 avgHr, 6 cadence, 7 distance, 8 timer
  - 9 ascent, 10 grade, 11 altitude, 12 clock, 13 wind, 14 none
  - Default `field1..9` = 0, 2, 13, 4, 6, 7, 8, 9, 10.
- Missing data shows `--`. Units follow the device: speed and distance from `distanceUnits`, ascent and altitude from `elevationUnits`, wind from `Units.resolve(UNIT_AUTO)`.
- Grade shows `--` below 5 km/h (1.39 m/s).
- 3 s power is the mean of the last 3 `compute()` `currentPower` values.
- Power zones use FTP fractions <0.55, <0.75, <0.90, <1.05, else 5. FTP 0 hides the bar.
- Zone colours, 1–5: grey, blue, green, orange, red. Speed vs average: green when faster, orange when slower. No data hides the bar and the cells move up.
- Wind vane triangle colours: head `0xEF9F27`, tail `0x1D9E75`, cross `0x378ADD`. Stale after 1800 s means the whole cell is grey; no data after 5400 s (`WindState`).
- No `wind` in field1..9 means no temporal event: `Background.deleteTemporalEvent()`. Otherwise register every 300 s.
- Zoom overlay: show "N cells" plus 6 level dots for about 1.5 s, and call `WatchUi.requestUpdate()` on every level change.
- Day or night from `getBackgroundColor()`: white means black text, black means white text. Grid lines 1–2 px.
- Minimum row height = `max(56, screenHeight / 9)` px. Max rows = `fieldHeight / minRow`. Max level = the highest level whose row count fits; one row shows cell 1 only.
- Names: never "Wahoo". The app name is "Zoom Page" in both languages. Strings are in English, plus zht in `resources-zht`.
- Manifest permissions: Background, Communications, Positioning, UserProfile (heart-rate zones). The app needs a new UUID.

## Review Focus

1. **Tap in the lower field of a 2-field layout.** It must use field-local Y. If the simulator reports screen coordinates (the 1040's lower field starts at y=236), fall back to `y - (screenHeight - fieldHeight)` whenever `y >= fieldHeight` (Task 6, Step 4).
2. **Double tap** (for example the Edge 1050 bell) changes the level once (`TapFilter` test `ignoresTapWithin500ms`).
3. **No power meter or no HR:** cells show `--` and the bar hides, with no crash (tests `powerAveragerNullWithoutData`, `zonesZeroWithoutData`).
4. **Stopped at a light:** grade shows `--` and does not jump when the rider restarts (`gradeNullBelow5kmh`, `gradeIgnoresNoDistance`).
5. **Half-page field or a short screen:** the level clamps to what fits, and taps cannot go past it (`maxLevelForRows`, `clampsLevelToRows`).

---

### Task 1: Move the wind code to `shared/`

**Files:**
- Move from `datafield/source/` to `shared/`: `WindMath.mc`, `WindState.mc`, `WindService.mc`, `OpenMeteo.mc`, `HeadingFilter.mc`, `Units.mc`, `StreakField.mc`.
- Move `datafield/source/tests/WindTests.mc` to `shared/tests/WindTests.mc`. Mark `approxEqual` as `(:test)`.
- Modify `datafield/monkey.jungle`: add `base.sourcePath = $(base.sourcePath);../shared`.

- [ ] Move the files unchanged, except the `(:test)` annotation on `approxEqual` and the comment `/t` → `-t`.
- [ ] Build the Wind Streaks unit-test prg for edge1040 and run `monkeydo ... -t`. Expect `PASSED (passed=11 ...)`; this also proves `../shared` and its subfolders are compiled.
- [ ] Build Wind Streaks for edge1040. Expected: `BUILD SUCCESSFUL`.

### Task 2: Exact-size launcher icons (both apps)

**Files:** Create `datafield/resources-<device>/drawables/launcher_icon.png` for the 8 devices. Later, Task 5 copies the same layout for `zoompage/`. Generate the icons with a Python/PIL script in the scratchpad.

- [ ] Build Wind Streaks with `-w` for all 8 models. Expected: no `WARNING` lines.

### Task 3: Shared wind vane, `WindTracker` and `WindSync`; Wind Streaks small layout

**Files:**
- Create `shared/WindVane.mc`, `shared/WindTracker.mc`, `shared/WindSync.mc`.
- Test: `shared/tests/WindVaneTests.mc`.
- Modify `datafield/source/WindFieldView.mc` (small layout, and `compute` delegates to `WindTracker`) and `datafield/source/WindFieldApp.mc` (uses `WindSync`).

**Interfaces — Produces:**
- `WindVane.trianglePoints(cx as Number, cy as Number, r as Number, relDeg as Float, size as Number) as Array<Array<Number>>`. Returns 3 points; point 0 is the tip, at radius `r - size`, pointing at the centre. The base straddles the ring.
- `WindVane.kindColor(kind as Number) as Number or Null`. Calm returns null.
- `WindVane.draw(dc, cx, cy, r, relDeg as Float or Null, triColor as Number or Null, fg as Number) as Void`. Draws the ring (pen 2), the rider chevron pointing up at the centre, and the triangle when `relDeg` and `triColor` are set.
- `class WindTracker`:
  - `update(info as Activity.Info) as Void` takes over the current `WindFieldView.compute` body unchanged: heading filter, saving `loc` every 60 s, Garmin poll every 60 s.
  - `headingDeg() as Float or Null`
  - `reading(windData, nowSec as Number) as WindReading or Null`
- `module WindSync`:
  - `FETCH_INTERVAL_SECONDS = 300`
  - `register() as Void` registers only if not already registered.
  - `unregister() as Void`
  - `accept(data) as Dictionary or Null` stores `"wind"` when `ok == true`.

- [ ] Write the test `trianglePointsTowardCentre`:
  - relDeg 0: tip x == cx and tip y < cy; base y < tip y.
  - relDeg 90: tip y == cy and tip x > cx.
  - relDeg 180: tip y > cy.
  - The tip distance to the centre is less than the base midpoint distance.
- [ ] Build `--unit-test`. Expected: compile error "Undefined symbol ... WindVane".
- [ ] Implement `WindVane`, `WindTracker` and `WindSync`.
- [ ] Switch `WindFieldView` to `WindTracker`, and switch its `drawSmall` arrow to `WindVane.draw`: radius `size`, colour `kindColor(kind)`, grey when stale. The full and half layouts stay as they are.
- [ ] Run the tests. Expected: 12/12 PASS.
- [ ] Run the simulator on edge1040 with 8 Fields A and look at the small layout. It shows the vane plus "順 18"-style text.

### Task 4: Zoom Page pure logic

**Files:**
- Create in `zoompage/source/`: `ZoomLayout.mc`, `TapFilter.mc`, `Metrics.mc` (`PowerAverager`, `GradeCalc`), `Zones.mc`, `FieldFormat.mc`.
- Test: `zoompage/source/tests/ZoomTests.mc`.
- Create `zoompage/monkey.jungle` and a minimal `manifest.xml` so tests build. Task 5 completes the app.

**Interfaces — Produces:**
- `ZoomLayout`:
  - `LEVEL_COUNTS = [1,2,3,5,7,9]`
  - `rowPattern(level) as Array<Number>`
  - `rowCount(level) as Number`
  - `maxLevelForRows(maxRows) as Number` (1..6)
  - `minRowHeight(screenH) as Number`
  - `cells(level, x, y, w, h) as Array<Array<Number>>`: `[x,y,w,h]` per cell, in order. Rows have equal height and the last row takes the remainder. The left column is `w/2` and the right is `w - w/2`.
- `class TapFilter`: `accept(nowMs as Number) as Boolean`. It compares with the previous tap, accepted or not.
- `class PowerAverager`: `add(watts as Number or Null) as Void`, `value() as Number or Null`.
- `class GradeCalc`:
  - `update(distM, altM, speedMps) as Void`
  - `value() as Number or Null`, as an integer percent.
  - Segment of at least 20 m, EMA α 0.5, clamped to ±40.
  - Null below 1.39 m/s.
- `Zones`:
  - `hrZone(hr, zones as Array<Number> or Null) as Number`. Returns 0 for no data, otherwise the first i in 1..5 with `hr <= zones[i]`, else 5.
  - `powerZone(watts, ftp) as Number`. Returns 0 when the FTP is 0 or there is no data.
  - `speedTrend(speed, avg) as Number`: 1 faster or equal, -1 slower, 0 no data.
- `FieldFormat`:
  - `value(code, metrics) as String`
  - `template(code) as String`. Templates: speed `"88.8"`, power `"888"`, distance `"888.8"`, timer `"8:88:88"`, clock `"88:88"`.
  - `timer(ms) as String`: `m:ss`, or `h:mm:ss` from 1 h.

- [ ] Write the tests:
  - `cellsForLevel4`: 200×300 gives `[0,0,200,100]`, `[0,100,100,100]`, `[100,100,100,100]`, `[0,200,100,100]`, `[100,200,100,100]`.
  - `rowPatterns`: all 6 levels.
  - `maxLevelForRows`: 1→1, 2→3, 3→4, 4→5, 5→6, 9→6.
  - `minRowHeight`: 470→56, 800→88.
  - `ignoresTapWithin500ms`: 0 ✓, 300 ✗, 700 ✗, 1300 ✓.
  - `powerAverager3s`: 100, 200, 300, 400 → 300.
  - `powerAveragerNullWithoutData`.
  - `gradeOnSteadyClimb`: 5 % over 100 m at 5 m/s → 5.
  - `gradeNullBelow5kmh`.
  - `gradeIgnoresNoDistance`.
  - `hrZones`: zones `[90,120,140,155,170,185]`, hr 100→1, 150→3, 190→5.
  - `zonesZeroWithoutData`.
  - `powerZonesFromFtp`: ftp 200, watts 100→1, 160→3, 230→5.
  - `timerFormat`: 65 000 → "1:05", 3 725 000 → "1:02:05".
- [ ] Build `--unit-test`. Expected: undefined-symbol errors.
- [ ] Implement until the tests pass.
- [ ] Run the tests. Expected: all PASS, including the shared tests.

### Task 5: Zoom Page app shell, settings and background

**Files:**
- Create in `zoompage/`: `manifest.xml` (final), `resources/strings/strings.xml`, `resources-zht/strings/strings.xml`, `resources/settings/properties.xml`, `resources/settings/settings.xml`, `resources/drawables/drawables.xml`, the per-device icons, `source/ZoomPageApp.mc`, `source/ZoomDelegate.mc`.

**Interfaces — Produces:**
- `ZoomPageApp.getInitialView()` returns `[view, new ZoomDelegate(view)]`.
- `onSettingsChanged()` calls `view.loadSettings()` and `view.applyLevelSetting()`, then registers or unregisters `WindSync` depending on whether wind is in the list.
- `ZoomDelegate.onTap(evt)` calls `view.onTapAt(evt.getCoordinates())` and returns true.

- [ ] Settings:
  - field1..9 lists with the 15 codes
  - level list: 1, 2, 3, 5, 7 or 9 cells
  - bar list: HR zones, power zones, speed vs average, off
  - ftp numeric 0–2000
  - windStyle list: simple or streaks
- [ ] Build edge1040 with `-w`. Expected: success, no warnings.

### Task 6: Zoom Page view

**Files:** Create `zoompage/source/ZoomPageView.mc` and `zoompage/source/WindCell.mc`.

- [ ] `compute`: feed `PowerAverager`, `GradeCalc` and `WindTracker`, and keep the latest `Activity.Info` values.
- [ ] `onUpdate`, top to bottom:
  - Theme from `getBackgroundColor()`.
  - Bar: height `max(6, h/60)`, shown only when there is data.
  - Rows: `effectiveLevel = min(level, maxLevelForRows(...))`. For each cell from `ZoomLayout.cells`, draw the small label at the top left ("Speed km/h") and the value centred.
  - Font choice: the largest of NUMBER_THAI_HOT, NUMBER_HOT, NUMBER_MEDIUM, NUMBER_MILD, LARGE, MEDIUM, SMALL, TINY whose `template(code)` fits. Cache the choice per level and cell, and step down only when the real text is wider.
  - Grid lines.
  - Overlay while it is less than 1.5 s old.
- [ ] `WindCell.draw`:
  - Vane with "逆 13", "順 8", "側 6", "無風" or "--".
  - Speed only when there is no heading.
  - A full-row cell adds "側風 從右 6 · 陣風 25 · Open-Meteo".
  - The streaks style draws a blue background with `StreakField`.
- [ ] `onTapAt([x,y])`:
  - `TapFilter`
  - Field-local Y (see Review Focus 1)
  - `y < h/2` → level − 1, else + 1, clamped to `[1, maxLevel]`
  - Save to Storage, start the overlay, `requestUpdate()`
- [ ] Run the simulator on edge1040:
  - 1 Field: tap the top and bottom halves; the level changes.
  - 2 Fields: tap the upper part of the lower field; the level goes down. Use this to settle the coordinate question.

### Task 7: Verify, capture, document

- [ ] Both apps, 8 models, `-w`: no `WARNING` or `ERROR` lines.
- [ ] Unit tests on edge1040 for both apps: everything PASS. Note that monkeydo exits 1 even on success, so check for `PASSED`.
- [ ] Simulator screenshots, saved to `docs/screenshots/` with `compose_layouts.py`:
  - Edge 1040 and 1050: the 6 levels.
  - Day and night.
  - Both wind styles.
  - Half page (2 Fields).
  - Wind Streaks small layout.
- [ ] Update `README.md` with how to build, test and simulate the Zoom Page.
- [ ] Report to the parent session:
  - the plan path
  - the files changed
  - build and test output
  - the screenshot paths
  - what to check on a real device: taps on 1040 and 1050, the 1050 double-tap bell, readability in sunlight
