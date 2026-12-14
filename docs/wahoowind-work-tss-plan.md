# WahooWind Work (kJ) and TSS Fields Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add two field choices to both WahooWind pages: Work in kJ (cell label `KJ`) and Training Stress Score (cell label `TSS`), both computed by WahooWind.

**Architecture:**
- The math lives in Metrics.mc and is unit-tested:
  - new class `WorkCalc`: integrates power over timer time;
  - new module function `Tss.score()`.
- `ZoomPageView` feeds `WorkCalc` from `compute()`, resets it in `onTimerReset()` and formats both new codes in `valueText()`.
- `FieldFormat` gets the codes, labels and templates. The on-device menu, both string files and the 18 phone-settings field lists get the two names.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0. Tests: `monkeyc --unit-test` + `monkeydo -t`.

**Spec:** docs/wahoowind-work-tss-design.md (user-approved 2026-12-09)

## Commands

- **T** (tests): `.superpowers/sdd/wahoowind-v2-plan/t.sh`. Builds the edge1040 test prg with `-w`, restarts the simulator and runs the tests. Exit 0 only with no build warnings and `PASSED`. A build error counts as the failing run for steps whose tests use new symbols.
- **B** (builds): `.superpowers/sdd/wahoowind-v2-plan/b.sh`. Release-builds all 8 models with `-w`. Prints one line per model; exit 0 only when all build with 0 warnings.
- **No git.** Skip commit steps. The controller snapshots the tree instead.

## Global Constraints

- **Products:** edge1040, edge1050, edge1060, edge540, edge840, edge550, edge850, edge1030plus. `minApiLevel` is 3.2.0.
- **Memory:** peak ≤ 85 % of `totalMemory`, i.e. 108,310 B of 127,424 B. Measure at least edge1030plus and edge1040. Baseline 2026-12-09 with the settings fix: 102,104 B and 62,096 B.
- **Stack:** the Edge 1030 Plus allows at most 9 method arguments. Big digits are still drawn only from the top level of `onUpdate`.
- **Settings compatibility:**
  - Codes 0–22 keep their meaning.
  - New codes: `F_WORK = 23`, `F_TSS = 24`, `F_COUNT = 25`.
  - `DEFAULT_FIELDS` and `DEFAULT_FIELDS_P2` do not change.
- **Settings reads** go through `SettingsUi.read` (2026-12-09 crash fix). Never call `Application.Properties.getValue` directly.
- **Copy:**
  - Cell labels: `KJ`, `TSS`.
  - English menu names: `Work (kJ)`, `Training stress (TSS)`.
  - Chinese menu names: `作功 kJ`, `訓練壓力 TSS`.
- **Missing data** shows `FieldFormat.NO_DATA` (`n/a`), like every other field.
- No MyGahoo or Wahoo code, graphics or font files.

## Review Focus

1. **Long pause, then resume** (café stop): Work must not jump. Timer time stands still while paused, so the first sample after resuming adds about 1 s of power, not the pause length. Pinned by `workSkipsPauses`.
2. **Activity saved or discarded** (timer back to 0), whether or not `onTimerReset` arrives: Work restarts and never adds a negative or huge chunk. Pinned by `workIgnoresBackwardsTimer`; the view's existing `TimerWatch` path calls `onTimerReset`.
3. **No power meter, or dropouts:** Work shows n/a until the first real power reading; null readings add nothing; 0 W with a power meter shows 0. Pinned by `workNeedsPower`.
4. **FTP not set (0) or NP not ready** (first 30 s): TSS shows n/a, never 0 and never a crash. Pinned by `tssNeedsNpTimerAndFtp`.
5. **Very long ride:** Work goes past 9,999 kJ (about 11 h at 250 W). That is wider than the `8888` template, which only sizes the font, so the text must still be the right integer. Pinned by `workLongRide`.

---

### Task 1: `WorkCalc` and `Tss.score`

**Files:**
- Modify: `zoompage/source/Metrics.mc` (append after `TimerWatch`)
- Create: `zoompage/source/tests/TrainingTests.mc`

**Interfaces:**
- Consumes: nothing new.
- Produces:
  - `class WorkCalc`:
    - `initialize()`
    - `sample(timerMs as Number or Null, running as Boolean, watts as Number or Null) as Void`
    - `kj() as Number or Null`
    - `reset() as Void`
  - `module Tss`: `score(np as Number or Null, timerMs as Number or Null, ftp as Number) as Number or Null`

- [ ] **Step 1: Write the failing tests** in `zoompage/source/tests/TrainingTests.mc`. Use the header of `LapTests.mc` (`import Toybox.Lang; import Toybox.Test;`). Use `Test.assert(x == null)` for nulls: `Test.assertEqual(x, null)` throws in this SDK.

```monkeyc
(:test)
function workAddsPowerOverTimerTime(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, 1000);                 // first reading only sets the start
    for (var t = 1000; t <= 10000; t += 1000) {
        w.sample(t, true, 1000);
    }
    Test.assertEqual(w.kj(), 10);            // 1000 W for 10 s
    w.sample(10500, true, 1000);             // half a second counts half
    Test.assertEqual(w.kj(), 11);            // 10.5 kJ rounds half up
    return true;
}

(:test)
function workSkipsPauses(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, 1000);
    w.sample(1000, true, 1000);              // 1 kJ
    w.sample(1000, false, 5000);             // paused: timer stands still
    w.sample(1000, false, 5000);
    w.sample(2000, true, 1000);              // resumed: +1 kJ, not the pause
    Test.assertEqual(w.kj(), 2);
    return true;
}

(:test)
function workIgnoresBackwardsTimer(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, 1000);
    w.sample(5000, true, 1000);              // 5 kJ
    w.sample(1000, true, 1000);              // timer went back: adds nothing
    w.sample(2000, true, 1000);              // +1 kJ from the new reading
    Test.assertEqual(w.kj(), 6);
    w.reset();
    Test.assert(w.kj() == null);
    return true;
}

(:test)
function workNeedsPower(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, null);
    w.sample(1000, true, null);
    Test.assert(w.kj() == null);             // no power meter
    w.sample(2000, true, 0);
    Test.assertEqual(w.kj(), 0);             // power meter, coasting
    return true;
}

(:test)
function workLongRide(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, 250);
    for (var t = 60000; t <= 12 * 3600000; t += 60000) {
        w.sample(t, true, 250);              // one-minute steps, 12 h at 250 W
    }
    Test.assertEqual(w.kj(), 10800);
    Test.assertEqual(FieldFormat.integer(w.kj()), "10800");
    return true;
}

(:test)
function tssFromNpTimeAndFtp(logger as Logger) as Boolean {
    Test.assertEqual(Tss.score(250, 3600000, 250), 100);   // 1 h at FTP
    Test.assertEqual(Tss.score(200, 1800000, 250), 32);    // 0.5 h × 0.8² × 100
    Test.assertEqual(Tss.score(300, 5400000, 250), 216);   // 1.5 h × 1.2² × 100
    return true;
}

(:test)
function tssNeedsNpTimerAndFtp(logger as Logger) as Boolean {
    Test.assert(Tss.score(null, 3600000, 250) == null);
    Test.assert(Tss.score(250, null, 250) == null);
    Test.assert(Tss.score(250, 3600000, 0) == null);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: the build fails because `WorkCalc` and `Tss` are undefined.

- [ ] **Step 3: Implement `WorkCalc` and `Tss` in `zoompage/source/Metrics.mc`.**
  - **`WorkCalc` state:** `_joules as Float` (0.0), `_prev as Number or Null`, `_seen as Boolean`.
  - **`sample()`:**
    - Ignore a null `timerMs`.
    - Otherwise remember the previous reading, store `timerMs` as `_prev`, and add `watts × (timerMs − prev) / 1000.0` joules.
    - Add only when `running`, `watts != null`, `prev != null` and `timerMs > prev`. Set `_seen` whenever it adds.
  - **`kj()`:** null until `_seen`, then `(_joules / 1000 + 0.5).toNumber()`.
  - **`reset()`:** clears all three fields.
  - **`Tss.score()`:**
    - Null when `np` or `timerMs` is null, or `ftp <= 0`.
    - Otherwise `(timerMs / 3600000.0 × f × f × 100 + 0.5).toNumber()`, where `f = np.toFloat() / ftp`.
  - **Doc comments:** one line each, in the style of `NpCalc`.

- [ ] **Step 4: Run T.** Expected: `PASSED`, 92 tests (85 + 7), 0 warnings.

- [ ] **Step 5: Snapshot** (controller; no git).

### Task 2: Wire the two fields into WahooWind

**Files:**
- Modify: `zoompage/source/FieldFormat.mc`:
  - add the codes to the enum;
  - `FIELD_ORDER`: insert `F_WORK, F_TSS` right after `F_WKG`;
  - `label()`: `F_WORK` → `"KJ"`, `F_TSS` → `"TSS"`;
  - `template()`: `F_WORK` → `"8888"`, `F_TSS` → `"888"`.
- Modify: `zoompage/source/ZoomPageView.mc`:
  - member `private var _work as WorkCalc;`, created next to `_np = new NpCalc();`;
  - `compute()`: `_work.sample(info.timerTime, running, info.currentPower);` right after `_np.sample(...)`;
  - `onTimerReset()`: `_work.reset();`;
  - `valueText()`: `F_WORK` → `FieldFormat.integer(_work.kj())`, `F_TSS` → `FieldFormat.integer(Tss.score(_np.value(), _timer, _ftp))`.
- Modify: `zoompage/source/SettingsMenu.mc`: in `SettingsUi.choices`, append `Rez.Strings.FWork, Rez.Strings.FTss` to `names`. `names` is indexed by code, so they land at 23 and 24.
- Modify the string files, after `FGear`:
  - `zoompage/resources/strings/strings.xml`: `<string id="FWork">Work (kJ)</string>`, `<string id="FTss">Training stress (TSS)</string>`.
  - `zoompage/resources-zht/strings/strings.xml`: `作功 kJ`, `訓練壓力 TSS`.
- Modify: `zoompage/resources/settings/settings.xml`. In each of the 18 field lists (`field1`–`field9`, `p2field1`–`p2field9`), add two lines right after `<listEntry value="19">@Strings.FWkg</listEntry>`: `<listEntry value="23">@Strings.FWork</listEntry>`, then `<listEntry value="24">@Strings.FTss</listEntry>`.
- Modify: `README.md`, in the field table and the notes below it (section with `| W/kg | W/KG |`):
  - **New rows after W/kg:**
    - `| 作功 | KJ | 計時中累加的功，單位 kJ |`
    - `| TSS | TSS | 用 NP、計時時間和 FTP 算的訓練壓力分數 |`
  - **New notes bullets:**
    - n/a cases: no power yet; NP not ready or FTP not set.
    - Pauses don't count; reset on save or discard.
    - Mid-ride load: Work and NP start at load while TSS uses the whole timer time, so TSS reads low.
    - Values can differ a little from Garmin's.
    - Set WahooWind's FTP to the Edge's FTP.
- Test: `zoompage/source/tests/FieldTests.mc`.

**Interfaces:**
- Consumes: `WorkCalc`, `Tss.score` (Task 1).
- Produces: `FieldFormat.F_WORK = 23`, `FieldFormat.F_TSS = 24`, `FieldFormat.F_COUNT = 25`.

- [ ] **Step 1: Write the failing tests** in `FieldTests.mc`:
  - `oldCodesUnchanged`: add `Test.assertEqual(FieldFormat.F_GEAR, 22);`.
  - `newFieldLabelsAndTemplates`:
    - codes become `[15, 16, 17, 18, 19, 20, 21, 22, 23, 24]`;
    - labels gain `"KJ", "TSS"`;
    - templates gain `"8888", "888"`.
  - Add:

```monkeyc
(:test)
function workAndTssFollowWkgInMenu(logger as Logger) as Boolean {
    var i = SettingChoices.indexOf(FieldFormat.FIELD_ORDER, FieldFormat.F_WKG);
    Test.assertEqual(FieldFormat.FIELD_ORDER[i + 1], FieldFormat.F_WORK);
    Test.assertEqual(FieldFormat.FIELD_ORDER[i + 2], FieldFormat.F_TSS);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: the build fails because `F_WORK` is undefined.

- [ ] **Step 3: Implement every file change listed above.**

- [ ] **Step 4: Run T, then B.**
  - **T:** `PASSED`, 93 tests, 0 warnings. `fieldOrderListsEveryCodeOnce` now covers 25 codes.
  - **B:** 8 × OK, warnings=0.

- [ ] **Step 5: Check the phone settings.** Run `grep -c 'value="23"' zoompage/resources/settings/settings.xml` and the same for `value="24"`: both print `18`. In every list the `FWork` line comes right after the `FWkg` line and right before the `FTss` line.

- [ ] **Step 6: Snapshot** (controller; no git).

---

## Final verification and delivery (controller)

1. **T and B** on the final tree, as in Task 2 Step 4.
2. **Memory:**
   - Move the scratchpad copy `memprobe-v2` aside so it is rebuilt from the current tree.
   - Run `bash <scratchpad>/memprobe-v2-tools/run.sh edge1030plus edge1040` and take the maximum `MEMPEAK` per model.
   - Both must be ≤ 108,310 B. Compare against the baseline above.
   - Then delete `zoompage/bin/WahooWindMem-*`.
3. **Simulator** (edge1040):
   - Set two page-2 cells to KJ and TSS and confirm the labels.
   - With no power, both show n/a.
   - With simulated power and the timer running, KJ rises; with FTP set, TSS shows a number.
4. **Sideload** `zoompage/bin/WahooWind-edge1040.prg` to the user's Edge 1040 Solar with libmtp, the same way as on 2026-12-09.
   - Don't wrap the tools in `timeout`.
   - Confirm the file size with `mtp-files`.
   - The user approved sending it once done ("完成後……再傳到碼表" → "好，照這樣做").
5. **Records:** update docs/development-notes.zh-TW.md's 2026-12-09 verification block (test count, builds, memory).
