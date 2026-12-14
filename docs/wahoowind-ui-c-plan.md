# Winhoo UI "C" Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make every Winhoo page look even. Labels get a bigger built-in font in the text colour. All half cells share one digit height ("88:88" fits). The top row is 1.5× as tall as the other rows. TIME and LAP T. show `--:--` before the timer starts. The wind cell shows one ▶/➤ arrow instead of the vane.

**Architecture:**
- `ZoomLayout.mc` gets more pure, unit-tested geometry:
  - weighted rows (`cells`, `rowHeight`);
  - the level that fits (`levelFor`);
  - the page's label font (`LABEL_FONTS`, `labelFontIndex`);
  - digit heights (`digitHeight`, `halfDigitHeight`).
- `BigDigits.mc`: side margin 4 % (at least 6 px); digits at most 85 % of the free height.
- `FieldFormat.mc`: `NOT_STARTED` and `timerText`.
- `ZoomPageView.mc` works out the label font, label height and half-cell digit height once per layout. It draws labels in the text colour.
- New `WindArrow.mc` (pure, unit-tested): arrow outlines and rotation, the arrow's box, the number height next to it, its colour, and where the "N" goes.
- `WindCell.mc` draws the arrow and its number. The vane, the rider chevron and the 逆／順／側 text go.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0. Tests: `monkeyc --unit-test` + `monkeydo -t`.

**Spec:** docs/wahoowind-ui-c-design.md (user-approved 2026-12-09: 「C可以」, with ▶ for weak and ➤ for strong wind, enlarged).

## Commands

All paths are relative to the project folder (`<project folder>`). Line numbers refer to the files as they are before Task 1.

- **Setup** (once, before Task 1):
  1. `git switch -c ui-c` from an up-to-date `main`.
  2. The scripts sign with `developer_key.der` in the project folder (git-ignored). If it is not there, export `KEY=<path of the key>` for every command. Never print, copy, move or commit the key.
- **T** (tests): `tools/test.sh`.
  - Builds the edge1040 unit-test prg with `-w` and runs it in a freshly restarted simulator.
  - Exit 0 only with no build warnings and `PASSED`.
  - When a step's tests use new symbols, a build error counts as the expected failing run.
- **B** (builds): `tools/build-all.sh`. Release-builds all 7 models with `-w`. Exit 0 only when all 7 build with 0 warnings.
- **M** (memory): `tools/memprobe/run.sh` (all 7 models).
  - Each run copies the current tree afresh. Take the largest `MEMPEAK` per model.
  - If `patch.py` stops with "expected 1 match", update that anchor in `tools/memprobe/patch.py` (it only edits the copy), never the project.
  - Delete `zoompage/bin/WinhooMem-*` afterwards.
- **Commits:** one commit per task on `ui-c`, ending with the Co-Authored-By line. Push and open a pull request only after the user's OK.

## Global Constraints

- **Products:** the x40, x50 and x60 Edges: edge540, edge840, edge1040, edge550, edge850, edge1050, edge1060. `minApiLevel` 3.2.0. The Edge 1030 Plus is no longer supported (user, 2026-12-11).
- **Memory:** peak ≤ 85 % of `totalMemory` (108,310 B of 127,424) on every model.
  - The earlier pre-rename baseline was 74,512–74,752 B. Each UI C peak was compared with its pre-UI C baseline measured in the same folder on 2026-12-11.
  - The prg stores every source file's full path, so compare only numbers measured in the same folder.
- **Stack:** the Edge VM stack is small. Big digits are still drawn only from the top level of `onUpdate`; `WindCell.draw` keeps returning a `[x, y, text, h, fg, bg]` spec.
- **Unchanged:** settings, field codes, default fields, the wind page (`WindPage.mc`, `shared/WindVane.mc`), zone-fill rules, the top bar, the page hint, the grid lines, `n/a`.
- **Fonts:** digits stay Barlow Condensed Bold (`DigitGlyphs.mc`). Labels use built-in fonts only. No new font or resource files.
- **Copy:** no MyGahoo, Wahoo or third-party code, graphics or fonts. The arrow is our own polygon.
- **Spec values:**
  - label font: largest of `FONT_MEDIUM`, `FONT_SMALL`, `FONT_TINY`, `FONT_XTINY` whose height is at most 37 % of the normal row height (2026-12-11 ruling);
  - digit margins 4 % of the cell width, at least 6 px; digits at most 85 % of the free height;
  - half cells fit "88:88", full rows fit "888";
  - `STRONG_KMH` 20.0; the arrow box keeps an 8 px gap before the number;
  - ▶ outline `[0,-1000, 566,825, -566,825]` and ➤ outline `[0,-1000, 720,694, 0,101, -720,694]`, in thousandths of the radius, tip first, pointing up.
- **memprobe anchors** in `ZoomPageView.mc` stay byte-identical:
  - the `_level2 = prop("p2level", …)` line;
  - `function onUpdate(dc as Graphics.Dc) as Void {`;
  - `var reading = _wind.reading(app.windData, now);` followed by `var heading = _wind.headingDeg();`;
  - `drawPageHint(dc, top, fg, bg);` followed by `return;`;
  - the closing `drawGrid(…);` / `drawPageHint(dc, top, fg, bg);` / `}` of `onUpdate`.
- **Screenshot-tool anchors** (`tools/sim/make_demo_v2.py`) stay byte-identical: `private function valueText(code as Number) as String {`, `private var _page as Number = 1;`, `private var _windOpen as Boolean = false;`, `private var _hintUntil as Number = 0;`, `Zones.fieldZone(code, _hr, _hrZones, _power.value(), _ftp)`.
- **Test helpers:** none new. The runner calls every `(:test)` function, and an unannotated helper ends up in release builds, so the new tests compare values inline.

## Review Focus

1. **Odd field width** (e.g. 279 px, split 139 + 140): the shared half-cell digit height must fit the narrower cell. Pinned by `halfDigitHeightOddWidth`.
2. **Half-screen data field:** the tall top row counts when deciding how many cells fit, so a 235 px field on the Edge 1040 shows 5 cells, not 7. Pinned by `levelForFitsRows`.
3. **Timer reset and laps:** `--:--` before the start, `--:--` again after the activity is reset, `0:00` at the start of a new lap. Pinned by `timerShowsNotStarted`.
4. **Wind label too wide for the "N"** (`WIND M/S`, or a small screen): the "N" moves left of the label, or is left out. It never overlaps the label. Pinned by `windArrowNPlacement`.
5. **Tiny wind cell** (a small field on the Edge 540): when the arrow box is smaller than `MIN_S`, the arrow is skipped and the number still shows. Pinned by `windArrowBoxTooSmall`.

## Plan decisions (the spec leaves these open)

- **"N" placement:** centred over the arrow when that leaves 2 px before the label's left edge. Otherwise it is right-aligned 2 px left of the label. If that would start left of the cell's x + 2, no "N" is drawn.
- **Calm text** ("無風" / "Calm"): the page's label font, in the text colour, right-aligned to the digit edge, baseline on the digit baseline. This matches the mock's ~0.6 × digit height on the Edge 1040.
- **Full-row wind cell:** the extra line keeps its place at the bottom (`FONT_XTINY` height + 4 px). The number and the arrow use the space above it. The digit height comes from the full-row rule on that space.
- **Layout key:** the key that triggers recomputing fonts uses the area height (`h - top`), so the top bar appearing or disappearing also refreshes the label font and digit height.
- **Arrow sizes.** The formula is binding. The spec's Edge 1040 example uses the 31 px label height recorded in the Traditional Chinese simulator.
- **Label font check:** `labelFontEdge1040` reads the simulator's real font heights. If `FONT_MEDIUM` is taller than 28 % of 85 px there, raise `LABEL_PCT` to the smallest value that gives `FONT_MEDIUM` at 85 px, ledger a Ruling and note it in the spec (the spec allows tuning when recorded).

---

### Task 1: Layout rules (rows, level, label font, digit heights, margins)

**Files:**
- Modify: `zoompage/source/ZoomLayout.mc`. `cells` (105–124); delete `maxLevelForRows` (67–76), `maxRows` (84–87) and the old `levelFor` (89–92); add the functions below.
- Modify: `zoompage/source/BigDigits.mc:83-100` (`sideMargin`, `fitHeight` and their comments).
- Modify: `zoompage/source/ZoomPageView.mc:287-288` (the `levelFor` call).
- Test: `zoompage/source/tests/ZoomTests.mc`, `zoompage/source/tests/BigDigitsTests.mc`.

**Interfaces:**
- Consumes: nothing new.
- Produces, in `module ZoomLayout`:
  - `const LABEL_PCT = 37;` (ruling 2026-12-11, see Label font check)
  - `const LABEL_FONTS = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;`
  - `function rowHeight(level as Number, h as Number) as Number`: the normal (shortest) row height. Levels 1–2: `h / rowCount(level)`. Levels 3–6: `h * 2 / (2 * rowCount(level) + 1)`.
  - `function cells(level as Number, x as Number, y as Number, w as Number, h as Number) as Array<Array<Number>>`: same signature. Levels 3–6: the top row is `h - (n - 1) * rowH` tall, every other row `rowH`. Levels 1–2 as today (the last row takes the remainder).
  - `function levelFor(stored as Number, fieldH as Number, screenH as Number) as Number`: the highest level from 1 to `clamp(stored, 1, MAX_LEVEL)` with `rowHeight(level, fieldH) >= minRowHeight(screenH)`; 1 when none fits.
  - `function labelFontIndex(rowH as Number, heights as Array<Number>) as Number`: the first index whose height is at most `rowH * LABEL_PCT / 100`; the last index when none is.
  - `function digitHeight(fullRow as Boolean, cw as Number, freeH as Number) as Number`: `BigDigits.fitHeight(fullRow ? "888" : "88:88", cw, freeH)`.
  - `function halfDigitHeight(w as Number, rowH as Number, labelH as Number) as Number`: `digitHeight(false, w / 2, rowH - labelH - 4)`.
- Produces, in `module BigDigits`: `const DIGIT_PCT = 85;`. `sideMargin` becomes 4 % of the width, at least 6 px. `fitHeight` caps at `freeH * DIGIT_PCT / 100`.
- Unchanged: `labelFont` (Task 3 deletes it), `labelRight`, `cellFill`, `rowPattern`, `rowCount`, `minRowHeight`, `cellAt`.

- [x] **Step 1: Write the failing tests.**
  - In `ZoomTests.mc`, delete `maxLevelsByRows`, `rowHeightsAndLimits` and `clampsLevelToRows`.
  - Replace `cellsForLevel4`, `cellsTakeRemainderAndOffset`, `cellAtFindsCells` and `labelRightSharesDigitEdge` with the versions below, and add the new tests. Keep `sameCell`.
  - In `BigDigitsTests.mc`, replace `fitHeightKeepsMargins`.

```monkeyc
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
function labelRightSharesDigitEdge(logger as Logger) as Boolean {
    // Digits end at x + cw - sideMargin (4 % of the cell width, at least 6 px).
    Test.assertEqual(ZoomLayout.labelRight(0, 480), 480 - 19);
    Test.assertEqual(ZoomLayout.labelRight(100, 200), 100 + 200 - 8);
    Test.assertEqual(ZoomLayout.labelRight(10, 50), 10 + 50 - 6);
    return true;
}

(:test)
function labelFontIndexPicks(logger as Logger) as Boolean {
    // Largest font at most 28 % of the normal row height; the smallest when none fits.
    var heights = [23, 20, 16, 12] as Array<Number>;
    Test.assertEqual(ZoomLayout.labelFontIndex(85, heights), 0);   // 23 <= 23
    Test.assertEqual(ZoomLayout.labelFontIndex(80, heights), 1);   // 22
    Test.assertEqual(ZoomLayout.labelFontIndex(58, heights), 2);   // 16
    Test.assertEqual(ZoomLayout.labelFontIndex(40, heights), 3);   // 11: none fits
    return true;
}

(:test)
function labelFontEdge1040(logger as Logger) as Boolean {
    // Spec: FONT_MEDIUM on both Edge 1040 pages (normal rows 85 and 104 px). T runs the edge1040 build.
    var heights = [] as Array<Number>;
    for (var i = 0; i < ZoomLayout.LABEL_FONTS.size(); i++) {
        heights.add(Graphics.getFontHeight(ZoomLayout.LABEL_FONTS[i]));
    }
    Test.assertEqual(ZoomLayout.labelFontIndex(85, heights), 0);
    Test.assertEqual(ZoomLayout.labelFontIndex(104, heights), 0);
    return true;
}

(:test)
function digitHeights(logger as Logger) as Boolean {
    // Half cells fit "88:88", full rows "888"; both at most 85 % of the free height.
    Test.assertEqual(ZoomLayout.digitHeight(false, 141, 58), 41);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 103), 87);
    Test.assertEqual(ZoomLayout.digitHeight(true, 282, 131), 111);
    Test.assertEqual(ZoomLayout.halfDigitHeight(282, 85, 23), 41);
    return true;
}

(:test)
function halfDigitHeightOddWidth(logger as Logger) as Boolean {
    // 279 px splits into 139 + 140: the shared height must fit the narrower cell.
    Test.assertEqual(ZoomLayout.halfDigitHeight(279, 85, 23), 40);
    Test.assertEqual(ZoomLayout.digitHeight(false, 140, 58), 41);
    Test.assert(BigDigits.width("88:88", 40) <= BigDigits.innerWidth(139));
    return true;
}
```

```monkeyc
(:test)
function fitHeightKeepsMargins(logger as Logger) as Boolean {
    Test.assertEqual(BigDigits.sideMargin(240), 9);
    Test.assertEqual(BigDigits.sideMargin(50), 6);
    Test.assertEqual(BigDigits.innerWidth(240), 222);
    var h = BigDigits.fitHeight("888", 240, 232);
    Test.assert(h <= 232 * 85 / 100);
    Test.assert(BigDigits.width("888", h) <= BigDigits.innerWidth(240));
    // A tall, narrow cell is limited by width; a wide, short one by height.
    Test.assertEqual(BigDigits.fitHeight("88", 470, 100), 85);
    Test.assert(BigDigits.width("88.8", BigDigits.fitHeight("88.8", 140, 400)) <= BigDigits.innerWidth(140));
    return true;
}
```

- [x] **Step 2: Run T.** Expected: BUILD FAILED (`rowHeight`, `labelFontIndex`, … not found).
- [x] **Step 3: Implement** the Interfaces above in `ZoomLayout.mc` and `BigDigits.mc`. In `ZoomPageView.onUpdate`, replace the two lines at 287–288 with `level = ZoomLayout.levelFor(level, h - top, _screenH);`.
- [x] **Step 4: Run T.** Expected: `PASSED (passed=132, failed=0, errors=0)`, no warnings. If only `labelFontEdge1040` fails, apply the "Label font check" plan decision.
- [x] **Step 5: Commit** `feat: weighted rows, page label font and shared digit heights`.

### Task 2: Number cells: labels, shared digit height, `--:--`

**Files:**
- Modify: `zoompage/source/FieldFormat.mc`: `NOT_STARTED` next to `NO_DATA` (line 39), `timerText` after `timer` (76–88).
- Modify: `zoompage/source/ZoomPageView.mc`:
  - fields 76–78;
  - `onUpdate` 258, 289–295 and 306;
  - `drawValueCell` 333–392;
  - `valueText` 431 and 447.
- Test: `zoompage/source/tests/ZoomTests.mc`.

**Interfaces:**
- Consumes (Task 1): `ZoomLayout.rowHeight`, `LABEL_FONTS`, `labelFontIndex`, `digitHeight`, `halfDigitHeight`.
- Produces:
  - `FieldFormat.NOT_STARTED = "--:--"`.
  - `FieldFormat.timerText(ms as Number or Null, activityMs as Number or Null) as String`: `NOT_STARTED` when `activityMs` is null or 0, otherwise `timer(ms)`.
  - `ZoomPageView`: private fields `_labelFont as Graphics.FontDefinition` (default `FONT_XTINY`), `_labelH as Number` (12) and `_halfH as Number` (20), set by a new `private function pageFonts(level as Number, w as Number, areaH as Number) as Void`. Task 3 adds one line to `pageFonts`.

- [x] **Step 1: Write the failing test** in `ZoomTests.mc`:

```monkeyc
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
```

- [x] **Step 2: Run T.** Expected: BUILD FAILED (`timerText` not found).
- [x] **Step 3: Implement** `NOT_STARTED` and `timerText` in `FieldFormat.mc`.
- [x] **Step 4: Run T.** Expected: `PASSED (passed=133, …)`, no warnings.
- [x] **Step 5: Wire the view.** The helpers are already tested; Final verification checks the result on screen.
  - **Fields:** delete `_cellDigitH`. Add `_labelFont`, `_labelH` and `_halfH`.
  - **`onUpdate`:**
    - Delete `var sub = …` (258).
    - Key: `var key = _page * 10000000 + level * 1000000 + w * 1000 + (h - top);`.
    - When the key changes, reset `_cellFont` as today and call `pageFonts(level, w, h - top)`.
    - Call `drawValueCell(dc, i, code, c, fg, bg)`.
  - **`pageFonts(level, w, areaH)`:**
    - `heights` = `Graphics.getFontHeight` of each `LABEL_FONTS` entry;
    - `rowH = ZoomLayout.rowHeight(level, areaH)`;
    - `_labelFont = LABEL_FONTS[labelFontIndex(rowH, heights)]`;
    - `_labelH = Graphics.getFontHeight(_labelFont)`;
    - `_halfH = ZoomLayout.halfDigitHeight(w, rowH, _labelH)`.
  - **`drawValueCell(dc, idx, code, c, fg, bg)`:**
    - No `sub` parameter. Zone-filled cells set `fg = Zones.textOn(fill)` as today.
    - The label is drawn in `fg` with `_labelFont`, at the same place. `labelH = _labelH`.
    - Digit height: `cw >= dc.getWidth() ? ZoomLayout.digitHeight(true, cw, maxH) : _halfH`, then `BigDigits.fitTo(value, h, BigDigits.innerWidth(cw))` as today. Delete the `_cellDigitH` / template block.
    - The `MIN_HEIGHT` check, the position (right, `bottom` margin) and the system-font fallback stay as they are.
  - **`valueText`:** `F_TIMER` returns `FieldFormat.timerText(_timer, _timer)`; `F_LAP_TIME` returns `FieldFormat.timerText(_laps.timeMs(_timer), _timer)`.
- [x] **Step 6: Run T, then B.** Expected: `PASSED (passed=133, …)` with no warnings; B prints 7 × `OK warnings=0 errors=0`.
- [x] **Step 7: Commit** `feat: white labels, one half-cell digit height, --:-- before the timer starts`.

### Task 3: Wind arrow

**Files:**
- Create: `zoompage/source/WindArrow.mc`.
- Create: `zoompage/source/tests/WindArrowTests.mc`.
- Modify: `zoompage/source/WindCell.mc` (most of the class; `WindCellMode` stays).
- Modify: `zoompage/source/ZoomPageView.mc` (`pageFonts`).
- Modify: `zoompage/source/ZoomLayout.mc:29-32` (delete `labelFont`) and `zoompage/source/tests/ZoomTests.mc` (delete `labelFontBySize`).

**Interfaces:**
- Consumes:
  - Task 1: `ZoomLayout.digitHeight`, `ZoomLayout.labelRight`, `BigDigits.sideMargin` / `innerWidth` / `width` / `fitTo`;
  - Task 2: `_labelFont`, `_labelH`, `_halfH`;
  - existing: `WindMath.normDeg` / `relativeAngle` / `headComponent` / `crossComponent` / `classify` / `KIND_*`, `WindVane.kindColor`, `Units.text`.
- Produces, in `module WindArrow` (`import Toybox.Graphics; import Toybox.Lang; import Toybox.Math;`):
  - `const STRONG_KMH = 20.0; const GAP = 8; const MIN_S = 10;`
  - `const WEAK = [0, -1000, 566, 825, -566, 825] as Array<Number>;` and `const STRONG = [0, -1000, 720, 694, 0, 101, -720, 694] as Array<Number>;`
  - `function isStrong(spdKmh as Float) as Boolean`: `spdKmh >= STRONG_KMH`.
  - `function flowDeg(fromDeg as Numeric) as Float`: `WindMath.normDeg(fromDeg + 180)`: where the wind blows to.
  - `function points(cx as Number, cy as Number, s as Number, deg as Float, strong as Boolean) as Array<Array<Number>>`:
    - `r = s / 2.0`; turn each outline point clockwise by `deg` (`a = Math.toRadians(deg)`): `x' = x·cos a − y·sin a`, `y' = x·sin a + y·cos a`;
    - scale by `r / 1000`; add the centre, rounded to the nearest pixel (`Math.round`).
    - The tip then points along `(sin a, −cos a)`. With `a = rel + 180` that is `WindMath.streakVector(rel)`, so the arrow and the wind page's streaks agree.
  - `function box(x as Number, y as Number, cw as Number, labelH as Number, numBottom as Number, digitH as Number) as Array<Number>`. Returns `[cx, cy, s]`:
    - `margin = BigDigits.sideMargin(cw)`; `slot = BigDigits.width("88", digitH)`;
    - `room = cw − 2·margin − slot − GAP`; `top = y + labelH + 2`; `iconH = numBottom − top`;
    - `s = min(room, iconH)`; `cx = x + margin + room / 2`; `cy = top + iconH / 2`.
  - `function numberHeight(text as String, h as Number) as Number`: `BigDigits.fitTo(text, h, BigDigits.width("88", h))`.
  - `function color(kind as Number, north as Boolean, blue as Boolean, stale as Boolean, fg as Number) as Number`:
    - `COLOR_LT_GRAY` when stale; else `fg` when north; else `COLOR_WHITE` when blue;
    - else `WindVane.kindColor(kind)`, or `fg` when that is null.
  - `function nLeft(cx as Number, nW as Number, cellX as Number, labelLeft as Number) as Number or Null`. The "N" placement plan decision:
    - `left = max(cx − nW / 2, cellX + 2)`; return it when `left + nW + 2 <= labelLeft`;
    - else `left = labelLeft − 2 − nW`, returned when `>= cellX + 2`, else null.
- Produces, in `WindCell`: `function configurePage(labelFont as Graphics.FontDefinition, labelH as Number, halfH as Number) as Void`. `draw` keeps its 8-argument signature.

- [x] **Step 1: Write the failing tests** in `WindArrowTests.mc` (`import Toybox.Graphics; import Toybox.Lang; import Toybox.Test;`):

```monkeyc
(:test)
function windArrowWeakPoints(logger as Logger) as Boolean {
    // s 60 -> r 30; tip first. Pointing up, then right (90 degrees clockwise).
    var exp = [[100, 70, 117, 125, 83, 125], [130, 100, 75, 117, 75, 83]] as Array<Array<Number>>;
    var deg = [0.0, 90.0] as Array<Float>;
    for (var k = 0; k < 2; k++) {
        var p = WindArrow.points(100, 100, 60, deg[k], false);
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
    // Pointing down (a headwind): tip, wing, notch, wing.
    var exp = [100, 130, 78, 79, 100, 97, 122, 79] as Array<Number>;
    var p = WindArrow.points(100, 100, 60, 180.0, true);
    Test.assertEqual(p.size(), 4);
    for (var i = 0; i < 4; i++) {
        Test.assertEqual(p[i][0], exp[2 * i]);
        Test.assertEqual(p[i][1], exp[2 * i + 1]);
    }
    return true;
}

(:test)
function windArrowStaysInCircle(logger as Logger) as Boolean {
    // Any direction, either shape: every corner within r + 1 px of the centre (r = 30).
    for (var a = 0; a < 360; a += 15) {
        for (var k = 0; k < 2; k++) {
            var p = WindArrow.points(100, 100, 60, a.toFloat(), k == 1);
            for (var i = 0; i < p.size(); i++) {
                var dx = p[i][0] - 100;
                var dy = p[i][1] - 100;
                Test.assert(dx * dx + dy * dy <= 31 * 31);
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
    // Edge 1040, 9-cell page, right cell of the first row: digits 41 px, digit bottom at 211.
    var b = WindArrow.box(141, 130, 141, 23, 211, 41);
    Test.assertEqual(b[0], 180);
    Test.assertEqual(b[1], 183);
    Test.assertEqual(b[2], 56);
    // 7-cell page (104 px rows): limited by the width.
    Test.assertEqual(WindArrow.box(141, 158, 141, 23, 258, 41)[2], 66);
    return true;
}

(:test)
function windArrowBoxTooSmall(logger as Logger) as Boolean {
    // A 50 px cell leaves a 3 px box: below MIN_S, so the cell shows only the number.
    Test.assert(WindArrow.box(0, 0, 50, 20, 30, 20)[2] < WindArrow.MIN_S);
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
```

- [x] **Step 2: Run T.** Expected: BUILD FAILED (`WindArrow` not found).
- [x] **Step 3: Implement** `WindArrow.mc` per the Interfaces.
- [x] **Step 4: Run T.** Expected: `PASSED (passed=142, …)`, no warnings.
- [x] **Step 5: Rewrite `WindCell`.** Keep the class comment's rule: per-draw state in fields, short helpers, the big number returned as a spec.
  - **Remove:**
    - fields `_sHeadShort`, `_sTailShort`, `_sCrossShort`, `_ay`, `_mainH`, `_kind`, `_r`, `_reach`, `_cy`, `_short`, `_shortFont`, `_shortW`, `_num`, `_target`, `_room`;
    - functions `layout`, `sizeVane`, `drawNorth`, `roomForNumber`, `vaneColor`, `kindAndNumber`, `digitTarget`;
    - the `WindVane.draw` call.
    - The strings stay in the resources (the wind page uses them).
  - **Add** fields `_labelH`, `_halfH`, `_numBottom`, `_digitH` and `configurePage` (stores the font and the two heights).
  - **`draw`:**
    1. Colours, blue background and blue streaks (`RELATIVE` mode only) as today.
    2. Draw the label: `_labelFont`, colour `_fg`, at `labelRight`, `y + 2`.
    3. Geometry:
       - `extraH = fullRow && mode == RELATIVE ? fontHeight(FONT_XTINY) + 4 : 0`;
       - `areaH = c[3] − extraH`; `bottom = max(4, c[3] / 25)`;
       - `_numBottom = c[1] + areaH − bottom`;
       - `_digitH = fullRow ? ZoomLayout.digitHeight(true, c[2], areaH − _labelH − 4) : _halfH`.
    4. When `extraH > 0`, draw `extraLine(...)` as today at `(c[0] + PAD, c[1] + areaH)` in `_sub`.
    5. `NONE` / `SPEED`: return the number spec for "n/a" or the speed, height `fitTo(text, _digitH, innerWidth)`, no arrow.
    6. `NORTH`: `flowDeg(dir)`, number = speed, arrow colour by `color(…, north = true, …)`.
    7. `RELATIVE`: `head`, `kind = classify(spd, head)`.
       - `KIND_CALM`: draw `_sCalm` per the "Calm text" plan decision and return null.
       - Otherwise `flowDeg(rel)`, number = `Units.text(kind == KIND_CROSS ? cross : head, _unit)`.
    8. Arrow:
       - `b = WindArrow.box(c[0], c[1], c[2], _labelH, _numBottom, _digitH)`.
       - When `b[2] >= MIN_S`, fill `points(b[0], b[1], b[2], flow, isStrong(spd))` in `color(kind, north, _blue, _stale, _fg)`.
       - In `NORTH`, also draw "N" (`FONT_XTINY`, `_fg`, top `c[1] + 2`) at `nLeft(b[0], width of "N", c[0], labelRight − label width)`. Skip it when that is null.
    9. Return the number spec, height `numberHeight(num, _digitH)`.
  - **Number spec helper:** right edge at `ZoomLayout.labelRight(c[0], c[2])`, bottom at `_numBottom`, `[x, y, text, h, _fg, _holes]`. When the text isn't supported or `h < MIN_HEIGHT`, draw it with `numberFont` right-aligned there and return null (same fallback as today).
  - **Split:** `draw` hands steps 5–9 to helpers of at most 7 arguments, e.g. `arrowNumber(dc, flow, kind, north, strong, num, label)`.
  - **View:** in `pageFonts`, call `_windCell.configurePage(_labelFont, _labelH, _halfH)`.
  - **Cleanup:** delete `ZoomLayout.labelFont` and the `labelFontBySize` test.
- [x] **Step 6: Run T, then B.** Expected: `PASSED (passed=141, …)` with no warnings; B prints 7 × `OK warnings=0 errors=0`.
- [x] **Step 7: Commit** `feat: wind cell arrow (weak and strong) instead of the vane`.

### Final verification

- [x] **1. Fresh T and B.** Mac, SDK 9.3.0, 2026-12-11. `zoompage` 141/141 passed, 0 warnings. `datafield` 13/13 passed. Both apps built for all 7 models with 0 warnings.
- [x] **2. M on all 7 models.** Peaks ranged from 74,888 to 74,952 B, within the 108,310 B limit. Each peak was compared with its same-folder baseline. Growth was under 1 KB on every model.
- [ ] **3. Screenshots.**
  - Not done: needs simulator screenshots via computer-use tools; the user is testing on the Edge 1040 instead (2026-12-11).
  - In `tools/sim/make_demo_v2.py`, add two variant options:
    - `spd` (default 18.0), used in the fixed `WindReading`;
    - `notimer`, which drops codes 8 (TIME) and 15 (LAP T.) from `DEMO`.
  - Add these variants:
    - `c7`: level 5 on both pages, heading on;
    - `c9`: level 6, heading on (▶ head wind 16);
    - `c9s`: level 6, heading on, `spd` 28 (➤);
    - `c9n`: level 6, no heading (north mode, "N", speed 18);
    - `c9t`: level 6, heading on, `notimer` (`--:--`).
  - Build:
    - Edge 1040: all five.
    - Edge 1050 and Edge 540: `c9` only.
    - Work folder: `.superpowers/sdd/wahoowind-ui-c-plan/demo`.
  - Load each with `tools/sim/load.sh`. Capture it with the background `app_screenshot` of the simulator (background computer-use tools only).
    - Edge 1040: night for all five, day for `c7` and `c9`.
    - Edge 1050 and Edge 540: night.
  - Check by eye:
    - labels white at night and black by day;
    - every half-cell number the same height (`1:47:26` and `52/13` smaller);
    - top row taller;
    - the arrow points down-left for wind from 60° with heading 30°;
    - "N" above the arrow in `c9n`, clear of the label;
    - `--:--` in `c9t`.
  - Compose with `tools/screenshots/compose_fit.py` into `docs/screenshots/wahoowind-ui-c-pages.png` and `docs/screenshots/wahoowind-ui-c-other-models.png`.
  - Delete `zoompage/bin/demo2-*`.
- [x] **4. Docs.**
  - **README `## Winhoo`:**
    - the label and digit rules (about line 279: 8 % / 75 % → the new rules);
    - the wind cell description (arrow, colours, "N", calm);
    - TIME and LAP T. `--:--`;
    - the memory paragraph: new numbers, and the folder-path note;
    - the screenshot list.
  - **Spec:**
    - the Edge 1040 arrow sizes computed from the formula;
    - any `LABEL_PCT` ruling;
    - the memory line (7 models, new peaks).
- [x] **5. Hand-over.** Write a hand-over note (state, rulings, memory, what is left).
- [ ] **6. Sideload** only after the user's OK in chat, as in docs/development-notes.zh-TW.md "安裝到碼表（側載）".
