# WahooWind Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Put the Wind Streaks full page into the data page app (opened by tapping the wind cell), rename the app WahooWind, and add on-device settings.

**Architecture:**
- `ZoomLayout` gains pure functions for the wind-page state and for hit-testing cells.
- A new `WindPage` class ports `datafield/source/WindFieldView.mc` drawLarge/drawSmall into a box. It returns the big number as a BigDigits spec, which `ZoomPageView.onUpdate` draws.
- A new `SettingsMenu.mc` (Menu2 plus a Picker for FTP) is returned from `ZoomPageApp.getSettingsView()`.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, `monkeyc --unit-test` + `monkeydo -t`.

**Spec:** docs/wahoowind-design.md

## Global Constraints

- Products: edge1040, edge1050, edge1060, edge540, edge840, edge550, edge850, edge1030plus. minApiLevel 3.2.0.
- Edge 1030 Plus: at most 9 method arguments.
- Edge VM stack is small: BigDigits.draw only from `ZoomPageView.onUpdate`.
- Data field memory 131,072 bytes; fillPolygon ≤ 64 points.
- App name string "WahooWind" (eng and zht). Folder, class names and app UUID 9d821db5-339f-4d01-b389-2a240063fa79 unchanged.
- `datafield/` and `shared/` are not modified.
- Build must stay at 0 warnings for all 8 models; all unit tests pass (Zoom Page suite includes shared tests).

## Review Focus

1. Tap reported in screen coordinates on a half-page field. The wind cell must still be hit; this uses the existing y correction in `onTapAt`, and the test is `cellAtFindsCells` for field coordinates.
2. Settings remove the last wind cell while the wind page is open. The page must close (`needsWind()` false).
3. Stack depth on Edge 1050 with the wind page. The number must be returned as a spec, never drawn inside WindPage.
4. Memory on Edge 1030 Plus with WindPage plus a second StreakField. The probe peak must stay well under 127 KB.
5. Edge 540/550 (no touch) with "Wind page" as the cells setting. The wind page must show, and weather must be fetched even without a wind cell.

---

### Task 1: Wind-page state and hit-testing in ZoomLayout

**Files:** Modify `zoompage/source/ZoomLayout.mc`; Test `zoompage/source/tests/ZoomTests.mc`

**Interfaces (produces):**
- `const WIND_PAGE = 0`, `const DEFAULT_LEVEL = 4`
- `startLevel(touch as Boolean, stored, setting as Number) as Number`:
  - touch and stored is a Number → `clamp(stored, 1, MAX_LEVEL)`
  - otherwise, setting == WIND_PAGE → DEFAULT_LEVEL
  - otherwise → setting
- `levelAfterSettings(current, oldSetting, newSetting, touch) as Number`: as before, but never returns WIND_PAGE (it keeps `current` instead).
- `windPageAfterSettings(open as Boolean, oldSetting, newSetting, touch) as Boolean`:
  - `!touch || newSetting != oldSetting` → `newSetting == WIND_PAGE`
  - otherwise → `open`
- `cellAt(cells as Array<Array<Number>>, x as Number, y as Number) as Number`: index of the first cell with x0 ≤ x < x0+w and y0 ≤ y < y0+h, or -1.

- [ ] Step 1: Write the tests.
  - `cellAtFindsCells`: level 4 cells over 200×300 at y offset 0. (10,10)→0, (150,150)→2, (199,299)→4, (200,10)→-1, (10,-1)→-1.
  - `startLevelHonoursWindPage`: (true, 3, 0)→3; (true, null, 0)→4; (false, 3, 0)→4; (false, null, 6)→6.
  - `settingsOpenWindPage`: windPageAfterSettings(false, 4, 0, true)→true; (true, 4, 4, true)→true; (true, 0, 3, true)→false; (true, 4, 4, false)→false.
  - Extend `settingsChangeKeepsTappedLevel`: levelAfterSettings(2, 4, 0, true)→2.
- [ ] Step 2: Run `ciq-test.sh zoompage edge1040 <log>`. Expected: BUILD FAILED (undefined symbols).
- [ ] Step 3: Implement the functions.
- [ ] Step 4: Run the tests. Expected: PASSED.

### Task 2: WindPage (port of the Wind Streaks page)

**Files:** Create `zoompage/source/WindPage.mc`; Modify strings (eng/zht: Waiting, StartRiding, MinAgo, JustNow); Test `ZoomTests.mc`

**Interfaces (produces):**
- `module WindPageLayout`:
  - `layoutFor(w, h) as Number`: 2 if h ≥ 300; else 1 if h ≥ 150 and w ≥ 140; else 0.
  - `numberCap(boxH as Number, full as Boolean) as Number`: full ? boxH/5 : boxH*3/10.
- `class WindPage`:
  - `configure(unit as Number)`
  - `draw(dc, box as Array<Number>, reading as WindReading or Null, heading as Float or Null, nowSec as Number) as Array or Null`: returns [x, y, text, capH, colour, holeColour] for BigDigits.draw, or null.

- [ ] Step 1: Tests `windPageLayoutThresholds` (layoutFor(282,462)→2, (282,228)→1, (130,228)→0, (282,140)→0) and `windPageNumberCap` (numberCap(462,true)→92, numberCap(228,false)→68).
- [ ] Step 2: Run. Expected: BUILD FAILED.
- [ ] Step 3: Implement WindPageLayout, then port the drawing.
  - Large layout: blue fill, StreakField streaks, chip, number via spec + unit label (FONT_SMALL), sub line, rider (scale by box w/282), footer when full.
  - Small layout: WindVane plus "逆 13".
  - The number cap is limited by `BigDigits.heightForWidth(num, w - 24 - unitW - 6)`; below MIN_HEIGHT, use the system font.
- [ ] Step 4: Run. Expected: PASSED.

### Task 3: Hook WindPage into the view and the app

**Files:** Modify `ZoomPageView.mc`, `ZoomPageApp.mc`, `resources/settings/settings.xml` (level entry value 0 "@Strings.LevelWind"), strings (LevelWind)

**Interfaces (consumes):** Task 1 functions, `WindPage.draw`.
- View:
  - `_windPage as Boolean`, `_lastCells`.
  - `needsWind()` = hasWindCell() || _settingLevel == WIND_PAGE.
  - `prop("level", 4, 0, MAX_LEVEL)`.
  - onTapAt:
    - wind page open → close it.
    - else `cellAt` hits a wind cell → open.
    - else zoom.
  - onUpdate:
    - Wind page open → draw the bar, then WindPage over [0, top, w, h-top], then draw its spec.
    - Otherwise → cells as before, and remember them in `_lastCells`.
  - applyLevelSetting uses windPageAfterSettings, then `&& needsWind()`.
- App: `syncBackground` uses `view.needsWind()`.
- [ ] Steps: build for edge1040, run tests (all pass), then load in the simulator. Tap the wind cell to open the page, and tap again to return.

### Task 4: On-device settings

**Files:** Create `zoompage/source/SettingsMenu.mc`; Modify `ZoomPageApp.mc` (`getSettingsView`), strings (FtpUnset); Test `ZoomTests.mc`

**Interfaces (produces):**
- `module SettingChoices`:
  - `FTP_VALUES = 112` entries: 0, then 50..600 step 5.
  - `ftpAt(i) as Number`; `ftpIndex(watts) as Number` (nearest; 0 for ≤ 0).
- Classes:
  - `SettingsMenu extends Menu2` + `SettingsDelegate extends Menu2InputDelegate`.
  - `ChoiceMenu`/`ChoiceDelegate`: writes the property key, updates the parent item's sub-label, pops.
  - `FtpPicker`/`FtpFactory`/`FtpPickerDelegate`.
- After every write: `(Application.getApp() as ZoomPageApp).onSettingsChanged()`.
- [ ] Step 1: Test `ftpChoices`: ftpAt(0)→0, ftpAt(1)→50, ftpAt(111)→600, ftpIndex(250)→41, ftpIndex(252)→41, ftpIndex(0)→0, ftpIndex(900)→111.
- [ ] Step 2: Run. Expected: BUILD FAILED.
- [ ] Step 3: Implement.
- [ ] Step 4: Run tests and all 8 builds.

Changed after the simulator check (2026-12-07):
- The FTP list became three digit wheels: `ftpDigits(watts) as Array<Number>` ([hundreds, tens, ones], clamped to 0..999) and `ftpFromDigits(d) as Number`; `DigitFactory` replaces `FtpFactory`. Tests `ftpDigitsSplitWatts` and `ftpFromDigitsJoinsWheels` replace `ftpChoices` / `ftpIndexNearestStep`. Reason: 40 taps from "not set" to 250 W.
- Menu titles use short strings `MenuLevel`, `MenuZoneFill`, `MenuFtp`: the phone titles were cut off on the Edge 1040 screen.

### Task 5: Rename and documents

- [ ] AppName "WahooWind" (eng, zht); manifest comment.
- [ ] README: replace the "Zoom Page" section with WahooWind (wind page, taps, settings on device and phone, sideload notes).
- [ ] Hand-over note in the shared notes folder.

### Task 6: Verify

- [ ] Unit tests: Zoom Page suite on edge1040; Wind Streaks suite unchanged.
- [ ] `ciq-build-all.sh` for zoompage and datafield: 16 builds, 0 warnings.
- [ ] Simulator screenshots, saved to `docs/screenshots/wahoowind-*.png`:
  - Edge 1040: 5 cells → tap the wind cell → wind page → tap → back.
  - Edge 1050: wind page.
  - Half-page layout.
  - Settings menu, if the simulator can open it.
- [ ] Memory probe for the wind page on edge1050 and edge1030plus.
