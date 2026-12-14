# WahooWind Di2 Battery Field Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a "Di2 battery" choice (cell label `DI2 %`) to both WahooWind pages. It reads the user's own Shimano Di2 battery over Bluetooth about every 30 minutes, and fills the cell light red at 25 % or less.

**Architecture:**
- `Di2Logic.mc` holds pure, unit-tested helpers:
  - serial number → stored code (FNV-1a);
  - which adverts count as candidates, and which devices to try;
  - the `di2` storage key.
- `Di2Flow.mc` is a pure state machine, unit-tested with fake devices and a fake store.
  - It owns scheduling, picking, learning, locking, skipping and timeouts.
  - It never calls Bluetooth. It queues commands, and the adapter runs them.
- `Di2Reader.mc` holds the app's only `BleDelegate`.
  - It registers the two profiles and runs the flow's commands.
  - It passes scan results and callbacks to `Di2Flow`, with `System.getTimer()`.
  - Edge 1030 Plus builds get a do-nothing `Di2Reader` instead (jungle annotations). Its menu doesn't offer the Di2 items.
- `ZoomPageApp` creates the reader in `getInitialView`. It starts or stops the reader when settings change, and stops it in `onStop`.
- `ZoomPageView` ticks the reader from `compute()` and draws the value.
- The on-device menu gets the field choice and "Forget Di2".

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.0, `Toybox.BluetoothLowEnergy`. Tests: `monkeyc --unit-test` + `monkeydo -t`.

**Spec:** docs/wahoowind-di2-battery-design.md (user-approved 2026-12-09, 「可以，定案」)

## Commands

- **Setup** (controller, once, before Task 1):
  - Create `.superpowers/sdd/wahoowind-di2-battery-plan/logs/`.
  - Copy `t.sh`, `b.sh`, `snap.sh` and `sim-restart.sh` from `.superpowers/sdd/wahoowind-work-tss-plan/`. Point `WS=` in `t.sh` and `snap.sh` at the new folder.
  - Measure today's memory baseline with **M** for edge1030plus and edge1040 on the untouched tree.
- **T** (tests): `.superpowers/sdd/wahoowind-di2-battery-plan/t.sh`.
  - Builds the edge1040 unit-test prg with `-w` and runs it in the simulator.
  - Exit 0 only with no build warnings and `PASSED`.
  - When a step's tests use new symbols, a build error counts as the expected failing run.
- **B** (builds): `.superpowers/sdd/wahoowind-di2-battery-plan/b.sh`. Release-builds all 8 models with `-w`. Exit 0 only when all 8 build with 0 warnings.
- **M** (memory): `bash <scratchpad>/memprobe-v2-tools/run.sh <models>`.
  - Move `<scratchpad>/memprobe-v2` aside first, so the copy is rebuilt from the current tree.
  - Take the largest `MEMPEAK` per model.
  - Delete `zoompage/bin/WahooWindMem-*` afterwards.
- **No git.** Skip commit steps. The controller runs `snap.sh take task-N` after each task.

## Global Constraints

- **Products:** edge1040, edge1050, edge1060, edge540, edge840, edge550, edge850, edge1030plus. `minApiLevel` 3.2.0.
- **Which models read the Di2:** all except edge1030plus.
  - The reader and all Di2-only code are annotated `(:di2)`. The Edge 1030 Plus stand-ins are `(:nodi2)`.
  - `monkey.jungle`: `base.excludeAnnotations = nodi2` and `edge1030plus.excludeAnnotations = di2`.
- **Memory:**
  - Peak ≤ 85 % of `totalMemory` (108,310 B) on every model.
  - The Edge 1030 Plus gets only the do-nothing stand-ins. Its peak should grow by well under 2 KB.
- **Stack:** at most 9 method arguments (Edge 1030 Plus). Big digits are still drawn only from the top level of `onUpdate`.
- **Settings compatibility:**
  - Codes 0–24 keep their meaning.
  - New: `F_DI2 = 25`, `F_COUNT = 26`.
  - `DEFAULT_FIELDS` and `DEFAULT_FIELDS_P2` do not change.
- **Settings reads** go through `SettingsUi.read`.
- **Copy:**
  - Cell label `DI2 %`, template `888`.
  - Menu names `Di2 battery` / `Di2 電量`.
  - Menu action `Forget Di2` / `忘記 Di2`.
- **Storage:** key `di2` holds only a Number (the code), written only in the foreground. Any other stored value counts as nothing stored.
- **Privacy:**
  - Never store, log or send the serial number or the code.
  - Each `System.println` line starts with `DI2 `, and its words are lower case (`t.sh` greps `FAIL`/`ERROR`).
- **Bluetooth:**
  - No bonding (`requestBond`), no writes, no notifications.
  - Register only two profiles:
    - 180F: 2A19 with the CCCD descriptor, as in `di2probe/source/ProbeSetup.mc`.
    - 180A: 2A25 only, no descriptors.
  - Register 180A only after 180F reports.
  - Bluetooth only in the foreground, and only after the first `sync(true)`.
- **Missing data:** `FieldFormat.NO_DATA` (`n/a`).
- **memprobe anchors** in `ZoomPageView.mc` stay byte-identical:
  - the `_level2 = prop("p2level", …)` line;
  - `function onUpdate(dc as Graphics.Dc) as Void {`;
  - `var reading = _wind.reading(app.windData, now);` followed by `var heading = _wind.headingDeg();`;
  - `drawPageHint(dc, top, fg, bg);` followed by `return;`;
  - the closing `drawGrid(…);` / `drawPageHint(dc, top, fg, bg);` / `}` of `onUpdate`.
- **Test helpers** that use Di2 classes are annotated `(:di2)`, never `(:test)`.
  - The runner calls every `(:test)` function as a test.
  - Like today's `sameCell`, these helpers compile into release builds; `(:di2)` keeps them out of the Edge 1030 Plus build.
- No MyGahoo, Wahoo or third-party Di2 app code, graphics or fonts.

## Review Focus

1. **Settings saved during a ride** (e.g. FTP): `onSettingsChanged` calls `sync(true)` again. Nothing may restart:
   - no second registration and no new scan;
   - the value stays;
   - the 30 min wait keeps running.

   Pinned by `di2FlowSyncTwiceChangesNothing`.
2. **Di2 cell removed while a read is in progress:**
   - disconnect at once, with no more Bluetooth;
   - late answers are ignored;
   - the last value is back when the cell returns.

   Pinned by `di2FlowCellRemovedMidRead`.
3. **Bluetooth callbacks that arrive after a timeout** (connect 25 s, read 10 s): ignored. No reads, no value, and the 2 min wait stands. Pinned by `di2FlowIgnoresLateCallbacks`.
4. **Link drops mid-read, or pairing fails** (the Di2 sleeps, the rider rolls away, or E-TUBE takes it):
   - counts as a failure, retried in 2 min;
   - the Di2 is not skipped;
   - the value stays.

   Pinned by `di2FlowLinkLostIsFailure`.
5. **Storage write fails while learning:** the battery is still shown and the Di2 is locked for this run, but nothing is remembered. Pinned by `di2FlowSaveFailStillLocks`.

## Plan decisions (the spec leaves these open)

- **Forget Di2 also clears the shown value:** the cell shows n/a until the newly picked Di2 is read, because the old number may be a friend's Di2.
- **"Forget Di2" leaves the menu** right after it is selected (no confirmation, as the spec says).
- **A Di2 without the Device Information service** counts as "no usable serial", not as a failed read.
- **When every candidate in a window turns out to be someone else's**, scanning starts a new 60 s round.
- **Turning the Di2 cell back on during a ride** starts a read at once, instead of waiting out the 30 min.
- **Menu-open memory** is measured on the Edge 1040 only. The other reader models' default peaks sit within about 1 KB of it (see Final verification, step 2).

---

### Task 1: Serial code, candidates, pick order and storage

**Files:**
- Create: `zoompage/source/Di2Logic.mc`
- Create: `zoompage/source/tests/Di2Tests.mc`

**Interfaces:**
- Consumes: nothing new.
- Produces (all `(:di2)`):
  - `module Di2Id`:
    - `fnv1a(bytes as ByteArray) as Number`
    - `code(serial as ByteArray or Null) as Number or Null`
  - `module Di2Pick`:
    - `isCandidate(companyIds as Array<Number>, appearance as Number, sensorService as Boolean) as Boolean`
    - `order(avgs as Array<Number>, learned as Boolean) as Array<Number>`
  - `class Di2Store`: `initialize()`, `load() as Number or Null`, `save(code as Number) as Boolean`, `clear() as Void`.
  - Test helper `sameList(a as Array<Number>, b as Array<Number>) as Boolean`, annotated `(:di2)`. Task 2's tests use it too.

- [ ] **Step 1: Write the failing tests** in `Di2Tests.mc`.
  - Header: `import Toybox.Application; import Toybox.Lang; import Toybox.Test;`.
  - Codes are signed 32-bit Numbers; each comment gives the hex value.
  - Use `Test.assert(x == null)` for nulls.

```monkeyc
(:di2)
function sameList(a as Array<Number>, b as Array<Number>) as Boolean {
    if (a.size() != b.size()) {
        return false;
    }
    for (var i = 0; i < a.size(); i++) {
        if (a[i] != b[i]) {
            return false;
        }
    }
    return true;
}

(:test)
function di2HashMatchesFnvVectors(logger as Logger) as Boolean {
    Test.assertEqual(Di2Id.fnv1a([]b), -2128831035);                                   // 0x811c9dc5
    Test.assertEqual(Di2Id.fnv1a([0x61]b), -468965076);                                // "a" 0xe40c292c
    Test.assertEqual(Di2Id.fnv1a([0x66, 0x6f, 0x6f, 0x62, 0x61, 0x72]b), -1080231576); // "foobar" 0xbf9cf968
    return true;
}

(:test)
function di2CodeDropsTrailingZeros(logger as Logger) as Boolean {
    var sn = [0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38]b;            // "SN12345678"
    Test.assertEqual(Di2Id.code(sn), -237104356);                                     // 0xf1de131c
    Test.assertEqual(Di2Id.code([0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x00, 0x00]b),
                     -237104356);
    Test.assertEqual(Di2Id.code([0x31, 0x32, 0x33, 0x34]b), -37477635);               // "1234" 0xfdc422fd: 4 bytes is enough
    return true;
}

(:test)
function di2UnusableSerials(logger as Logger) as Boolean {
    Test.assert(Di2Id.code(null) == null);
    Test.assert(Di2Id.code([]b) == null);
    Test.assert(Di2Id.code([0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30]b) == null); // "00000000"
    Test.assert(Di2Id.code([0x00, 0x00, 0x00, 0x00, 0x00]b) == null);
    Test.assert(Di2Id.code([0x41, 0x42, 0x43, 0x00, 0x00, 0x00]b) == null);            // 3 bytes once the zeros go
    // 11 letters and digits, like the user's Di2 (made-up value)
    Test.assert(Di2Id.code([0x4b, 0x37, 0x32, 0x41, 0x30, 0x39, 0x31, 0x34, 0x42, 0x35, 0x58]b) != null);
    return true;
}

(:test)
function di2CandidateNeedsShimanoAndNoSensor(logger as Logger) as Boolean {
    Test.assert(Di2Pick.isCandidate([0x044A], 1152, false));         // the user's Di2: appearance 1152, no services
    Test.assert(Di2Pick.isCandidate([0x0059, 0x044A], 0, false));
    Test.assert(!Di2Pick.isCandidate([0x0059], 1152, false));        // not Shimano
    Test.assert(!Di2Pick.isCandidate([] as Array<Number>, 1152, false));
    for (var a = 1153; a <= 1157; a++) {                             // cycling computer, speed, cadence, power, speed+cadence
        Test.assert(!Di2Pick.isCandidate([0x044A], a, false));
    }
    Test.assert(Di2Pick.isCandidate([0x044A], 1158, false));
    Test.assert(!Di2Pick.isCandidate([0x044A], 1152, true));         // lists service 1816 or 1818
    return true;
}

(:test)
function di2FirstPickNeedsStrengthAndLead(logger as Logger) as Boolean {
    var none = [] as Array<Number>;
    Test.assert(sameList(Di2Pick.order([-62], false), [0]));         // alone: only the -80 dBm floor
    Test.assert(sameList(Di2Pick.order([-80], false), [0]));
    Test.assert(sameList(Di2Pick.order([-81], false), none));
    Test.assert(sameList(Di2Pick.order([-75, -60, -66], false), [1])); // 6 dB ahead of the next
    Test.assert(sameList(Di2Pick.order([-65, -60], false), none));     // only 5 dB ahead
    Test.assert(sameList(Di2Pick.order(none, false), none));
    return true;
}

(:test)
function di2LearnedTriesStrongestFirst(logger as Logger) as Boolean {
    Test.assert(sameList(Di2Pick.order([-85, -60, -91, -62], true), [1, 3, 0])); // >= -90 dBm, no lead needed
    Test.assert(sameList(Di2Pick.order([-90], true), [0]));
    Test.assert(sameList(Di2Pick.order([-91], true), [] as Array<Number>));
    return true;
}

(:test)
function di2StoreReadsOnlyNumbers(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    var s = new Di2Store();
    var wrote = s.save(-237104356);
    var back = s.load();
    Application.Storage.setValue("di2", "nope");
    var text = s.load();
    s.clear();
    var gone = s.load();
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(wrote);
    Test.assertEqual(back, -237104356);
    Test.assert(text == null);                                       // not a Number: nothing remembered
    Test.assert(gone == null);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: the build fails because `Di2Id`, `Di2Pick` and `Di2Store` are undefined.

- [ ] **Step 3: Implement `Di2Logic.mc`.** Annotate each module and the class `(:di2)`, with one-line `//!` doc comments.
  - **`fnv1a`:** offset basis 0x811c9dc5, prime 16777619, 32-bit wrap-around. The tests pin the signed Number result.
  - **`code`:**
    - Drop trailing 0x00 bytes.
    - Return null when the input is null, fewer than 4 bytes are left, or all bytes are equal.
    - Otherwise return `fnv1a` of the trimmed bytes.
  - **`isCandidate`:** true only when all three hold:
    - `0x044A` (Shimano) is in `companyIds`;
    - `appearance` is not 1153–1157;
    - `sensorService` is false.
  - **`order`:** device indexes sorted by average, strongest first; ties keep index order.
    - Learned: every index whose average is ≥ −90.
    - Not learned: `[best]` when best ≥ −80 and it is alone or ≥ 6 dB ahead of the second; otherwise `[]`.
  - **`Di2Store`** (key `"di2"`):
    - `load()` returns the stored value only if it is a Number.
    - `save()` returns false when `Application.Storage.setValue` throws anything.
    - `clear()` calls `deleteValue`.

- [ ] **Step 4: Run T.** Expected: `PASSED`, 100 tests (93 + 7), 0 warnings.

- [ ] **Step 5: Snapshot** (controller; no git).

### Task 2: The `Di2Flow` state machine

**Files:**
- Create: `zoompage/source/Di2Flow.mc`
- Create: `zoompage/source/tests/Di2FlowTests.mc`
- Modify: `zoompage/manifest.xml`: add `<iq:uses-permission id="BluetoothLowEnergy"/>` after the `Background` line. `Di2Flow` imports `Toybox.BluetoothLowEnergy` for the `ScanResult` cast.

**Interfaces:**
- Consumes: `Di2Id.code`, `Di2Pick.order`, `Di2Store`, `sameList` (Task 1).
- Produces (all `(:di2)`):
  - `module Di2Cmd { enum { NONE, REGISTER, SCAN_ON, SCAN_OFF, CONNECT, READ_SERIAL, READ_BATTERY, DISCONNECT } }`
  - `class Di2Flow`:
    - `initialize(store as Di2Store)`
    - Inputs. `now` is the `System.getTimer()` value in ms.
      - `sync(on as Boolean, now as Number) as Void`: whether a shown page has the Di2 cell.
      - `registered(ok as Boolean, now as Number) as Void`: true when both profiles registered; false when either failed.
      - `seen(dev as Object, rssi as Number, now as Number) as Void`: a candidate advert. `dev` is its `ScanResult`.
      - `connected(hasBattery as Boolean, now as Number) as Void`
      - `serialRead(ok as Boolean, serial as ByteArray or Null, now as Number) as Void`: `ok` with a null serial means the device has no serial characteristic.
      - `batteryRead(ok as Boolean, level as Number or Null, now as Number) as Void`: `level` is byte 0 of 2A19.
      - `disconnected(now as Number) as Void`: the link ended without a DISCONNECT command (pairing failed or link lost).
      - `forget(now as Number) as Void`
      - `tick(now as Number) as Void`: once a second.
    - Outputs:
      - `take() as Number`: the next queued command, or `Di2Cmd.NONE`.
      - `target() as Object or Null`: the device the last CONNECT is for.
      - `percent() as Number or Null`

**Behaviour.** The tests pin every row.
- Times compare as differences (`now - start >= length`), never as due times, so `getTimer()` wrap-around is safe.
- Lengths in ms:
  - candidate window: 5 000;
  - scan round: 60 000;
  - unlocked pause: 60 000;
  - connect: 25 000;
  - each read: 10 000;
  - after a good read: 1 800 000;
  - after a failure: 120 000.

| State | Event | Commands | Then |
|---|---|---|---|
| OFF | `sync(true)`, never registered | REGISTER | REG |
| OFF | `sync(true)`, registered | SCAN_ON | SCAN, new round |
| REG | `sync(on)` | — | record on/off only; registration is already under way |
| REG | `registered(true)` | SCAN_ON, if still on | SCAN, or OFF if `sync(false)` came meanwhile |
| REG | `registered(false)` | — | DEAD: ignores every event except `forget` for the rest of the run |
| SCAN | `seen`, device in the skip list | — | ignore |
| SCAN, locked | `seen` the locked device | CONNECT | CONN; target = this `ScanResult` |
| SCAN, locked | `seen` any other device | — | ignore |
| SCAN, unlocked | `seen` | — | add the RSSI to this device's window; see the notes below |
| SCAN, unlocked | `tick`, window open ≥ 5 000 | CONNECT, if `Di2Pick.order(averages, stored code != null)` is not empty | CONN to the first index; queue the rest. Clear the window either way |
| SCAN, unlocked | `tick`, round ≥ 60 000 | SCAN_OFF | WAIT 60 000 |
| SCAN, locked | `tick`, round ≥ 60 000 | SCAN_OFF | WAIT 120 000 |
| WAIT | `tick`, waited long enough | SCAN_ON | SCAN, new round |
| CONN | `connected(true)` | READ_SERIAL | SERIAL |
| CONN | `connected(false)` | DISCONNECT | skip the device; next |
| CONN | `tick` ≥ 25 000 | DISCONNECT | WAIT 120 000 |
| SERIAL | `serialRead(false)` | DISCONNECT | WAIT 120 000; the device is not skipped |
| SERIAL | a code is stored and the read code differs or is null | DISCONNECT | skip the device; next |
| SERIAL | otherwise | READ_BATTERY | BATT. If nothing is stored, keep the read code (maybe null) as pending |
| BATT | ok and 0 ≤ level ≤ 100 | DISCONNECT | percent = level. Save the pending code (if any; a failed save just means nothing is remembered). Lock this device. WAIT 1 800 000 |
| BATT | not ok, null, or > 100 | DISCONNECT | WAIT 120 000; percent unchanged |
| SERIAL, BATT | `tick` ≥ 10 000 | DISCONNECT | WAIT 120 000 |
| CONN, SERIAL, BATT | `disconnected` | — | WAIT 120 000 |
| SCAN | `sync(false)` | SCAN_OFF | OFF |
| CONN, SERIAL, BATT | `sync(false)` | DISCONNECT | OFF |
| WAIT | `sync(false)` | — | OFF |
| CONN, SERIAL, BATT | `forget` | DISCONNECT, SCAN_ON | clear (below); SCAN, new round |
| SCAN, WAIT | `forget` | SCAN_ON | clear; SCAN, new round |
| OFF, REG, DEAD | `forget` | — | clear |

- **Window:**
  - It opens at the first candidate seen.
  - It holds at most 16 devices, keeping the newest `ScanResult` for each one.
  - Averages are integer `sum / count`.
- **next:** CONNECT the next queued device. If the queue is empty: SCAN_ON, new round.
- **skip the device:** add it to the skip list (at most 10; the oldest drops out). If it is the locked device, unlock.
- **clear:** delete the stored code (`store.clear()`), and clear the lock, skip list, pending code and percent.
- Events not in the table do nothing. A `sync` that doesn't change on/off does nothing.
- **Same device:** compare with `isSameDevice`, casting the stored `Object`s to `BluetoothLowEnergy.ScanResult` for the call.
  - The tests pass `FakeDev` objects that have their own `isSameDevice`.
  - `as` casts are compile-time only.
- **Log** one line each for:
  - a pick: the window averages, strongest first, and the chosen device;
  - the serial verdict:
    - `learned`, after the battery read saved the code;
    - `same`;
    - `other`;
    - `none`, for no usable serial or a failed save;
  - the battery value, or the read failure;
  - a registration failure.

- [ ] **Step 1: Write the failing tests** in `Di2FlowTests.mc` (`import Toybox.Lang; import Toybox.Test;`). Write the helpers first, then the 21 tests.

```monkeyc
//! Scan result stand-in: two FakeDevs are the same device when their ids match.
(:di2)
class FakeDev {
    var id as Number;
    function initialize(n as Number) {
        id = n;
    }
    function isSameDevice(other as Object) as Boolean {
        return (other as FakeDev).id == id;
    }
}

//! Storage stand-in. failSave makes save() report a write failure.
(:di2)
class FakeStore extends Di2Store {
    var code as Number or Null = null;
    var failSave as Boolean = false;
    function initialize() {
        Di2Store.initialize();
    }
    function load() as Number or Null {
        return code;
    }
    function save(c as Number) as Boolean {
        if (failSave) {
            return false;
        }
        code = c;
        return true;
    }
    function clear() as Void {
        code = null;
    }
}

(:di2)
function snA() as ByteArray {                       // "SN12345678": code -237104356
    return [0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38]b;
}

(:di2)
function snB() as ByteArray {                       // another Di2's serial
    return [0x4b, 0x37, 0x32, 0x41, 0x30, 0x39, 0x31, 0x34, 0x42, 0x35, 0x58]b;
}

(:di2)
function drain(f as Di2Flow) as Array<Number> {
    var out = [] as Array<Number>;
    for (var c = f.take(); c != Di2Cmd.NONE; c = f.take()) {
        out.add(c);
    }
    return out;
}

//! True when the commands queued since the last drain are exactly `want`.
(:di2)
function cmdsAre(f as Di2Flow, want as Array<Number>) as Boolean {
    return sameList(drain(f), want);
}

(:di2)
function noCmds(f as Di2Flow) as Boolean {
    return drain(f).size() == 0;
}

//! A flow that has registered and is scanning. Its scan round started at 100 ms.
(:di2)
function scanningFlow(store as FakeStore) as Di2Flow {
    var f = new Di2Flow(store);
    f.sync(true, 0);
    f.registered(true, 100);
    drain(f);
    return f;
}

//! One good read of `dev`, starting while scanning: seen at t, picked at t + 5000 (or at once when
//! locked), connected at t + 6000, serial at t + 6100, battery at t + 6200. Then 30 min wait from t + 6200.
(:di2)
function lockOn(f as Di2Flow, dev as FakeDev, serial as ByteArray, level as Number, t as Number) as Void {
    f.seen(dev, -60, t);
    f.tick(t + 5000);
    f.connected(true, t + 6000);
    f.serialRead(true, serial, t + 6100);
    f.batteryRead(true, level, t + 6200);
    drain(f);
}

(:test)
function di2FlowRegistersOnceThenScans(logger as Logger) as Boolean {
    var f = new Di2Flow(new FakeStore());
    Test.assert(noCmds(f));                         // nothing until a page shows the cell
    f.sync(true, 0);
    Test.assert(cmdsAre(f, [Di2Cmd.REGISTER]));
    f.registered(true, 50);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.sync(false, 60);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_OFF]));
    f.sync(true, 70);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));      // registered once per run
    return true;
}

(:test)
function di2FlowStopsWhenRegistrationFails(logger as Logger) as Boolean {
    var f = new Di2Flow(new FakeStore());
    f.sync(true, 0);
    f.registered(false, 50);
    drain(f);
    f.sync(false, 60);
    f.sync(true, 70);
    f.tick(999999);
    f.seen(new FakeDev(1), -60, 1000000);
    Test.assert(noCmds(f));                         // no more Bluetooth this run
    Test.assert(f.percent() == null);
    return true;
}

(:test)
function di2FlowUnlockedScansAMinutePausesAMinute(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    f.tick(60099);
    Test.assert(noCmds(f));
    f.tick(60100);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_OFF]));
    f.tick(120099);
    Test.assert(noCmds(f));
    f.tick(120100);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    return true;
}

(:test)
function di2FlowFirstPickAveragesAndWaitsForALead(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    var a = new FakeDev(1);
    var b = new FakeDev(2);
    f.seen(a, -50, 1000);
    f.seen(a, -90, 2000);                           // a averages -70
    f.seen(b, -75, 3000);                           // only 5 dB behind
    f.tick(6000);
    Test.assert(noCmds(f));                         // no clear winner: keep listening
    f.seen(a, -62, 7000);                           // a new window
    f.seen(b, -75, 8000);
    f.tick(11999);
    Test.assert(noCmds(f));
    f.tick(12000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    Test.assert(f.target() == a);
    return true;
}

(:test)
function di2FlowFirstReadLearnsAndLocks(logger as Logger) as Boolean {
    var store = new FakeStore();
    var f = scanningFlow(store);
    var a = new FakeDev(1);
    f.seen(a, -62, 1000);
    f.tick(5999);
    Test.assert(noCmds(f));
    f.tick(6000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    Test.assert(f.target() == a);
    f.connected(true, 9000);
    Test.assert(cmdsAre(f, [Di2Cmd.READ_SERIAL]));
    f.serialRead(true, snA(), 9100);
    Test.assert(cmdsAre(f, [Di2Cmd.READ_BATTERY]));
    Test.assert(store.code == null);                // remembered only after both reads
    f.batteryRead(true, 70, 9200);
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    Test.assertEqual(f.percent(), 70);
    Test.assertEqual(store.code, -237104356);
    return true;
}

(:test)
function di2FlowLockedRereadsEveryThirtyMinutes(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    lockOn(f, new FakeDev(1), snA(), 70, 1000);     // done at 7200
    f.tick(1807199);
    Test.assert(noCmds(f));
    f.tick(1807200);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.seen(new FakeDev(2), -40, 1807300);           // another Shimano device: ignored while locked
    f.tick(1812300);
    Test.assert(noCmds(f));
    var again = new FakeDev(1);                     // the locked Di2, seen again
    f.seen(again, -75, 1812400);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));      // at once: no window, no lead needed
    Test.assert(f.target() == again);
    return true;
}

(:test)
function di2FlowLockedNotSeenRetriesInTwoMinutes(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    lockOn(f, new FakeDev(1), snA(), 70, 1000);
    f.tick(1807200);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.tick(1867199);
    Test.assert(noCmds(f));
    f.tick(1867200);                                // 60 s without the locked Di2
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_OFF]));
    f.tick(1987199);
    Test.assert(noCmds(f));
    f.tick(1987200);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    Test.assertEqual(f.percent(), 70);              // a failure keeps the last value
    return true;
}

(:test)
function di2FlowLearnedTriesStrongestFirst(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;                        // snA() remembered
    var f = scanningFlow(store);
    var a = new FakeDev(1);                         // own Di2
    var b = new FakeDev(2);                         // a friend's Di2
    var c = new FakeDev(3);                         // a Di2 without a usable serial
    f.seen(a, -70, 1000);
    f.seen(b, -50, 1100);
    f.seen(c, -55, 1200);
    f.tick(6000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    Test.assert(f.target() == b);
    f.connected(true, 7000);
    f.serialRead(true, snB(), 7100);                // other code: no battery read, next one
    Test.assert(cmdsAre(f, [Di2Cmd.READ_SERIAL, Di2Cmd.DISCONNECT, Di2Cmd.CONNECT]));
    Test.assert(f.target() == c);
    f.connected(true, 8000);
    f.serialRead(true, [0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30]b, 8100);
    Test.assert(cmdsAre(f, [Di2Cmd.READ_SERIAL, Di2Cmd.DISCONNECT, Di2Cmd.CONNECT]));
    Test.assert(f.target() == a);
    f.connected(true, 9000);
    f.serialRead(true, snA(), 9100);
    Test.assert(cmdsAre(f, [Di2Cmd.READ_SERIAL, Di2Cmd.READ_BATTERY]));
    f.batteryRead(true, 64, 9200);
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    Test.assertEqual(f.percent(), 64);
    Test.assertEqual(store.code, -237104356);
    return true;
}

(:test)
function di2FlowSkipListKeepsTenNewest(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;
    var f = scanningFlow(store);
    var t = 1000;
    for (var i = 1; i <= 11; i++) {                 // eleven friends' Di2s, each read once and skipped
        f.seen(new FakeDev(i), -60, t);
        f.tick(t + 5000);
        f.connected(true, t + 6000);
        f.serialRead(true, snB(), t + 6100);
        t += 10000;
    }
    drain(f);
    f.seen(new FakeDev(2), -60, t);                 // still skipped this run
    f.tick(t + 5000);
    Test.assert(noCmds(f));
    f.seen(new FakeDev(1), -60, t + 5100);          // dropped when the 11th was added
    f.tick(t + 10100);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    Test.assertEqual((f.target() as FakeDev).id, 1);
    return true;
}

(:test)
function di2FlowSerialFailureIsNotASkip(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;
    var f = scanningFlow(store);
    f.seen(new FakeDev(1), -60, 1000);
    f.tick(6000);
    f.connected(true, 7000);
    drain(f);
    f.serialRead(false, null, 7100);                // read error, or the Di2 is busy
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    f.tick(127099);
    Test.assert(noCmds(f));
    f.tick(127100);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.seen(new FakeDev(1), -60, 128000);            // not skipped
    f.tick(133000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    return true;
}

(:test)
function di2FlowTimeoutsAreFailures(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    f.seen(new FakeDev(1), -60, 1000);
    f.tick(6000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    f.tick(30999);
    Test.assert(noCmds(f));
    f.tick(31000);                                  // no connection after 25 s
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    f.tick(151000);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.seen(new FakeDev(1), -60, 152000);
    f.tick(157000);
    f.connected(true, 158000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT, Di2Cmd.READ_SERIAL]));
    f.tick(167999);
    Test.assert(noCmds(f));
    f.tick(168000);                                 // no answer after 10 s
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    return true;
}

(:test)
function di2FlowNoBatteryServiceSkipsDevice(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    f.seen(new FakeDev(1), -60, 1000);
    f.tick(6000);
    f.connected(false, 7000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT, Di2Cmd.DISCONNECT, Di2Cmd.SCAN_ON]));
    f.seen(new FakeDev(1), -60, 8000);              // skipped for the rest of the run
    f.tick(13000);
    Test.assert(noCmds(f));
    return true;
}

(:test)
function di2FlowUnusableSerialLocksWithoutMemory(logger as Logger) as Boolean {
    var store = new FakeStore();
    var f = scanningFlow(store);
    lockOn(f, new FakeDev(1), [0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30]b, 55, 1000);
    Test.assertEqual(f.percent(), 55);
    Test.assert(store.code == null);                // nothing remembered
    f.tick(1807200);
    f.seen(new FakeDev(1), -70, 1807300);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON, Di2Cmd.CONNECT]));   // locked to it for this run
    return true;
}

(:test)
function di2FlowKeepsLastValueOnFailure(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    var a = new FakeDev(1);
    lockOn(f, a, snA(), 100, 1000);                 // 100 is a valid reading
    Test.assertEqual(f.percent(), 100);
    f.tick(1807200);
    f.seen(a, -60, 1807300);
    f.connected(true, 1808000);
    f.serialRead(true, snA(), 1808100);
    drain(f);
    f.batteryRead(true, 101, 1808200);              // impossible value: a failed read
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    Test.assertEqual(f.percent(), 100);
    f.tick(1928199);
    Test.assert(noCmds(f));
    f.tick(1928200);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    return true;
}

(:test)
function di2FlowForgetWhileReading(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;
    var f = scanningFlow(store);
    f.seen(new FakeDev(2), -55, 1000);              // a friend's Di2: skipped
    f.tick(6000);
    f.connected(true, 7000);
    f.serialRead(true, snB(), 7100);
    lockOn(f, new FakeDev(1), snA(), 70, 8000);     // own Di2 locked; done at 14200
    f.tick(1814200);
    f.seen(new FakeDev(1), -60, 1814300);
    f.connected(true, 1815000);
    drain(f);
    f.forget(1815100);                              // Forget Di2 while the serial read is pending
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT, Di2Cmd.SCAN_ON]));
    Test.assert(store.code == null);
    Test.assert(f.percent() == null);
    f.seen(new FakeDev(2), -55, 1816000);           // lock and skip list cleared: the friend's counts again
    f.tick(1821000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    Test.assertEqual((f.target() as FakeDev).id, 2);
    return true;
}

(:test)
function di2FlowForgetWhenIdle(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;
    var f = new Di2Flow(store);
    f.forget(0);                                    // cell not in use: no Bluetooth at all
    Test.assert(noCmds(f));
    Test.assert(store.code == null);
    f.sync(true, 10);
    f.registered(true, 20);
    lockOn(f, new FakeDev(1), snA(), 70, 1000);     // now waiting 30 min
    f.forget(8000);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));      // a new pick starts at once
    return true;
}

(:test)
function di2FlowSyncTwiceChangesNothing(logger as Logger) as Boolean {
    var f = new Di2Flow(new FakeStore());
    f.sync(true, 0);
    f.sync(true, 10);
    Test.assert(cmdsAre(f, [Di2Cmd.REGISTER]));
    f.registered(true, 20);
    f.sync(true, 30);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    lockOn(f, new FakeDev(1), snA(), 70, 1000);     // done at 7200
    f.sync(true, 8000);                             // e.g. FTP changed in the settings
    Test.assert(noCmds(f));
    Test.assertEqual(f.percent(), 70);
    f.tick(1807199);
    Test.assert(noCmds(f));                         // the 30 min wait neither restarted nor cut short
    f.tick(1807200);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    return true;
}

(:test)
function di2FlowCellRemovedMidRead(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    var a = new FakeDev(1);
    lockOn(f, a, snA(), 70, 1000);
    f.tick(1807200);
    f.seen(a, -60, 1807300);
    f.connected(true, 1808000);
    drain(f);
    f.sync(false, 1808100);                         // Di2 cell removed while the serial read is pending
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));
    f.serialRead(true, snA(), 1808200);             // the late answer changes nothing
    f.tick(9999999);
    Test.assert(noCmds(f));
    f.sync(true, 10000000);                         // cell back
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    Test.assertEqual(f.percent(), 70);
    return true;
}

(:test)
function di2FlowIgnoresLateCallbacks(logger as Logger) as Boolean {
    var f = scanningFlow(new FakeStore());
    f.seen(new FakeDev(1), -60, 1000);
    f.tick(6000);
    f.tick(31000);                                  // connect timeout
    drain(f);
    f.connected(true, 32000);                       // late callbacks after giving up
    f.serialRead(true, snA(), 32100);
    f.batteryRead(true, 50, 32200);
    f.disconnected(32300);
    Test.assert(noCmds(f));
    Test.assert(f.percent() == null);
    f.tick(150999);
    Test.assert(noCmds(f));                         // still the 2 min wait from 31000
    f.tick(151000);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    return true;
}

(:test)
function di2FlowLinkLostIsFailure(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.code = -237104356;
    var f = scanningFlow(store);
    f.seen(new FakeDev(1), -60, 1000);
    f.tick(6000);
    f.connected(true, 7000);
    drain(f);
    f.disconnected(7100);                           // the Di2 dropped the link (pairing failure is the same event)
    Test.assert(noCmds(f));                         // nothing left to unpair
    f.tick(127099);
    Test.assert(noCmds(f));
    f.tick(127100);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON]));
    f.seen(new FakeDev(1), -60, 128000);            // not skipped
    f.tick(133000);
    Test.assert(cmdsAre(f, [Di2Cmd.CONNECT]));
    return true;
}

(:test)
function di2FlowSaveFailStillLocks(logger as Logger) as Boolean {
    var store = new FakeStore();
    store.failSave = true;                          // storage full or write error
    var f = scanningFlow(store);
    lockOn(f, new FakeDev(1), snA(), 70, 1000);
    Test.assertEqual(f.percent(), 70);
    Test.assert(store.code == null);
    f.tick(1807200);
    f.seen(new FakeDev(1), -70, 1807300);
    Test.assert(cmdsAre(f, [Di2Cmd.SCAN_ON, Di2Cmd.CONNECT]));   // locked for this run anyway
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: the build fails because `Di2Flow` and `Di2Cmd` are undefined.

- [ ] **Step 3: Implement `Di2Flow.mc`** to the table above, plus the manifest permission.
  - The command queue is an Array, popped from the front.
  - The skip list and window are Arrays of `Object`. They are compared through one private `same(a, b)` helper that does the `ScanResult` cast.
  - States are Number constants.

- [ ] **Step 4: Run T.** Expected: `PASSED`, 121 tests, 0 warnings.

- [ ] **Step 5: Snapshot** (controller; no git).

### Task 3: Bluetooth adapter and the Edge 1030 Plus switch

**Files:**
- Create: `zoompage/source/Di2Reader.mc`
- Modify: `zoompage/monkey.jungle`
- Modify: `zoompage/source/tests/Di2Tests.mc` (one test)

**Interfaces:**
- Consumes: `Di2Flow`, `Di2Cmd`, `Di2Store`, `Di2Pick.isCandidate` (Tasks 1–2).
- Produces:
  - `class Di2Reader`, in two versions:
    - `(:di2)`: the real one; extends `BluetoothLowEnergy.BleDelegate`.
    - `(:nodi2)`: the same public methods, doing nothing; `percent()` returns null.
    - Public methods: `initialize()`, `sync(on as Boolean) as Void`, `tick() as Void`, `stop() as Void`, `forget() as Void`, `percent() as Number or Null`.
  - `module Di2Build`, in `Di2Reader.mc`, with a `(:di2)` and a `(:nodi2)` version of each function:
    - `on() as Boolean`: true / false.
    - `learned() as Boolean`: `new Di2Store().load() != null` / false.
    - `forget() as Void`: `new Di2Store().clear()` / does nothing. Used when the settings menu opens outside a ride.

- [ ] **Step 1: Write the failing test** (append to `Di2Tests.mc`):

```monkeyc
(:test)
function di2BuildHasReaderOnEdge1040(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    Application.Storage.setValue("di2", 12345);
    var known = Di2Build.learned();
    Di2Build.forget();
    var after = Di2Build.learned();
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(Di2Build.on());
    Test.assert(known);
    Test.assert(!after);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: the build fails because `Di2Build` is undefined.

- [ ] **Step 3: Implement.**
  - **`monkey.jungle`:** add, with a one-line comment (the Edge 1030 Plus has no memory to spare):
    - `base.excludeAnnotations = nodi2`
    - `edge1030plus.excludeAnnotations = di2`
  - **Real `Di2Reader`:** modeled on `di2probe/source/Probe.mc`. Use the same calls, with the same try/catch around `pairDevice`, `unpairDevice` and `requestRead`.
    - **`initialize`:**
      - Create `_flow = new Di2Flow(new Di2Store())`.
      - Build the six UUIDs once (180F, 2A19, 180A, 2A25, 1816, 1818), the way ProbeSetup's `sig()` does.
    - **`sync(on)`:**
      - On the first `sync(true)`, call `BluetoothLowEnergy.setDelegate(self)`.
      - Then pass the event to the flow and run its commands.
      - `tick()`, `stop()` (same as `sync(false)`) and `forget()` work the same way. `tick()` does nothing before the first `sync(true)`.
    - **Commands** (take until `NONE`):
      - REGISTER: register 180F. In `onProfileRegister`:
        - after 180F succeeds, register 180A;
        - after 180A succeeds, report `registered(true)`;
        - on any non-success status or exception, report `registered(false)`.
      - SCAN_ON / SCAN_OFF: `setScanState`.
      - CONNECT: scan off. Report `disconnected(now)` when `getAvailableConnectionCount() == 0`, or when `pairDevice(target)` returns null or throws. Otherwise keep the `Device`.
      - READ_SERIAL: `requestRead()` on 180A/2A25.
        - Characteristic missing: `serialRead(true, null)`.
        - Exception: `serialRead(false, null)`.
      - READ_BATTERY: `requestRead()` on 180F/2A19. Missing or exception: `batteryRead(false, null)`.
      - DISCONNECT: clear the stored `Device` first, then `unpairDevice`. Don't report `disconnected` for this.
    - **Callbacks.** Run the flow's commands after every callback.
      - `onScanResults`: handle at most 60 results per call, as the probe does. For each result:
        - collect the `:companyId` values from `getManufacturerSpecificDataIterator()`;
        - set `sensorService` when any of `getServiceUuids()` equals 1816 or 1818;
        - pass candidates on as `seen(r, r.getRssi(), now)`.
      - `onConnectedStateChanged`: only while holding a `Device`.
        - CONNECTED: `connected(<180F has 2A19>, now)`.
        - DISCONNECTED: clear the `Device`, then `disconnected(now)`.
      - `onCharacteristicRead`:
        - 2A25: `serialRead(status == STATUS_SUCCESS, value, now)`.
        - 2A19: `batteryRead(ok, value.size() > 0 ? value[0] : null, now)`.
    - **Log** `DI2 conn ok` / `DI2 conn fail` and `DI2 disc`.
  - **Stand-in `Di2Reader`:** `(:nodi2)`, with empty method bodies.

- [ ] **Step 4: Run T, then B.**
  - **T:** `PASSED`, 122 tests, 0 warnings.
  - **B:** 8 × OK, warnings=0.

- [ ] **Step 5: Check the split** in the debug files B writes:
  - `grep -c Di2Flow zoompage/bin/WahooWind-edge1030plus.prg.debug.xml` prints 0.
  - The same grep for `Di2Reader` prints more than 0 (the stand-in).
  - `grep -c Di2Flow zoompage/bin/WahooWind-edge1040.prg.debug.xml` prints more than 0.

- [ ] **Step 6: Snapshot** (controller; no git).

### Task 4: The Di2 battery cell

**Files:**
- Modify `zoompage/source/FieldFormat.mc`:
  - enum: `F_DI2 = 25`, `F_COUNT = 26`;
  - `FIELD_ORDER`: `F_DI2` right after `F_BATTERY`;
  - `template()`: `F_DI2` joins the `F_BATTERY` group (`"888"`);
  - `label()`: `F_DI2` → `"DI2 %"`.
- Modify `zoompage/source/SettingsMenu.mc`:
  - Add `SettingChoices.fieldOrder(hasDi2 as Boolean) as Array<Number>`: `FIELD_ORDER`, without `F_DI2` when `hasDi2` is false.
  - `SettingsUi.choices`: append `Rez.Strings.FDi2` to `names` (index 25), and use `var order = SettingChoices.fieldOrder(Di2Build.on());`.
- Modify `zoompage/source/Zones.mc`: add `di2Fill(pct as Number or Null, bg as Number) as Number or Null`.
  - For pct ≤ 25: `0x4F1A1A` when `textOn(bg)` is white (dark background), otherwise `0xF5C0C0`.
  - Null when pct is null or > 25.
  - Comment: `0xE24B4A` at 35 % over white or black.
- Modify `zoompage/source/Pages.mc`:
  - Add `hasCode(fields as Array<Number>, level as Number, code as Number) as Boolean`: today's `hasWind` body, using `code`.
  - `hasWind(fields, level)` becomes `return hasCode(fields, level, FieldFormat.F_WIND);`.
  - Add `shows(code as Number, fields1 as Array<Number>, level1 as Number, fields2 as Array<Number>, level2 as Number, touch as Boolean) as Boolean`: page 1 has it, or page 2 has it and `twoPages(level2, touch)`.
- Modify `zoompage/source/ZoomPageView.mc`:
  - `initialize(di2 as Di2Reader)`; store it in `private var _di2 as Di2Reader;`.
  - `compute()`: last line `_di2.tick();`.
  - `valueText()`: `F_DI2` → `FieldFormat.integer(_di2.percent())`.
  - `drawValueCell()`: `var fill = code == FieldFormat.F_DI2 ? Zones.di2Fill(_di2.percent(), bg) : (_zoneFill ? <today's expression> : null);`. The Di2 fill ignores the zone-colour setting.
  - `needsDi2() as Boolean`: `Pages.shows(FieldFormat.F_DI2, _fields1, _level1, _fields2, _level2, _touch)`.
- Modify `zoompage/source/ZoomPageApp.mc`:
  - `private var _di2 = null;` (untyped, like `_view`).
  - `getInitialView`:
    - `var di2 = new Di2Reader(); _di2 = di2; var view = new ZoomPageView(di2);`
    - after `syncBackground(view)`: `di2.sync(view.needsDi2());`
  - `onSettingsChanged`: inside the `_view != null` block, after `syncBackground(view)`: `(_di2 as Di2Reader).sync(view.needsDi2());`.
  - Add `function onStop(state as Dictionary or Null) as Void`: `if (_di2 != null) { (_di2 as Di2Reader).stop(); }`. The background process also calls `onStop`; there `_di2` is null.
- Modify the string files, after `FTss`:
  - `zoompage/resources/strings/strings.xml`: `<string id="FDi2">Di2 battery</string>`
  - `zoompage/resources-zht/strings/strings.xml`: `<string id="FDi2">Di2 電量</string>`
- Modify `zoompage/resources/settings/settings.xml`: in each of the 18 field lists, add `<listEntry value="25">@Strings.FDi2</listEntry>` right after `<listEntry value="21">@Strings.FBattery</listEntry>`.
- Tests:
  - `zoompage/source/tests/FieldTests.mc`
  - `zoompage/source/tests/SettingsTests.mc`
  - `zoompage/source/tests/ZoomTests.mc`
  - `zoompage/source/tests/PagesTests.mc`

**Interfaces:**
- Consumes: `Di2Reader`, `Di2Build.on()` (Task 3).
- Produces:
  - `FieldFormat.F_DI2 = 25`, `F_COUNT = 26`
  - `ZoomPageView.needsDi2()`
  - `SettingChoices.fieldOrder(hasDi2)`
  - `Zones.di2Fill(pct, bg)`
  - `Pages.hasCode(...)`, `Pages.shows(...)`

- [ ] **Step 1: Write the failing tests.**
  - `FieldTests.oldCodesUnchanged`: add `Test.assertEqual(FieldFormat.F_TSS, 24);`.
  - `FieldTests.newFieldLabelsAndTemplates`: add code `25`, label `"DI2 %"` and template `"888"`.
  - Add:

```monkeyc
// SettingsTests.mc
(:test)
function di2FollowsBatteryInMenu(logger as Logger) as Boolean {
    var all = SettingChoices.fieldOrder(true);
    var i = SettingChoices.indexOf(all, FieldFormat.F_BATTERY);
    Test.assertEqual(all[i + 1], FieldFormat.F_DI2);
    var cut = SettingChoices.fieldOrder(false);                      // models without the reader
    Test.assertEqual(cut.size(), all.size() - 1);
    Test.assertEqual(SettingChoices.indexOf(cut, FieldFormat.F_DI2), -1);
    Test.assertEqual(cut[i + 1], FieldFormat.F_NONE);
    return true;
}

// ZoomTests.mc. di2Fill has no zone-fill argument: the view checks F_DI2 before _zoneFill.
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

// PagesTests.mc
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
```

- [ ] **Step 2: Run T.** Expected: the build fails because `F_DI2` is undefined.

- [ ] **Step 3: Implement every file change listed above.**

- [ ] **Step 4: Run T, then B.**
  - **T:** `PASSED`, 125 tests, 0 warnings. `fieldOrderListsEveryCodeOnce` now covers 26 codes.
  - **B:** 8 × OK, warnings=0.

- [ ] **Step 5: Check the phone settings.** Both commands print `18`:
  - `grep -c 'value="25">@Strings.FDi2' zoompage/resources/settings/settings.xml`
  - `grep -A1 'value="21">@Strings.FBattery' zoompage/resources/settings/settings.xml | grep -c FDi2`

- [ ] **Step 6: Snapshot** (controller; no git).

### Task 5: Forget Di2, README and privacy text

**Files:**
- Modify `zoompage/source/SettingsMenu.mc`:
  - `SettingsMenu.initialize()`: when `Di2Build.learned()`, add a last item: `addItem(new WatchUi.MenuItem(SettingsUi.text(Rez.Strings.MenuForgetDi2), null, "di2forget", null));`.
  - `SettingsDelegate`:
    - `initialize(menu as WatchUi.Menu2)` stores the menu.
    - `onSelect` handles `"di2forget"` before the final `else`, with no confirmation step:
      1. `(Application.getApp() as ZoomPageApp).forgetDi2();`
      2. `_menu.deleteItem(_menu.findItemById("di2forget"));` (both API 3.0.0)
      3. `WatchUi.requestUpdate();`
- Modify `zoompage/source/ZoomPageApp.mc`:
  - `getSettingsView`: `var menu = new SettingsMenu(); return [menu, new SettingsDelegate(menu)];`.
  - Add `function forgetDi2() as Void`:
    - when `_di2 != null`: `(_di2 as Di2Reader).forget()`;
    - otherwise (settings opened outside a ride): `Di2Build.forget()`.
- Modify the string files, after `MenuFtp`:
  - eng: `<string id="MenuForgetDi2">Forget Di2</string>`
  - zht: `<string id="MenuForgetDi2">忘記 Di2</string>`
- Modify `README.md`. Write it in Chinese, in the README's style:
  - **Field table:** after the 碼表電量 row, add `| Di2 電量 | DI2 % | Shimano Di2 的電量，用藍牙讀，約每 30 分鐘讀一次 |`.
  - **Notes under the table**, one bullet each:
    1. The first read comes once the Di2 is found: shift to wake it, and a number appears within about 20 s. After that it reads about every 30 min, connecting just long enough to read. A failed read keeps the last number and is retried in 2 min. The cell shows n/a until the first read since the field started.
    2. The first good read remembers a code computed from the Di2's serial number, not the serial itself. After that only that Di2 is read. Other riders' Di2s are connected once per ride to check their serial, then left alone: about 10 s, no battery read, nothing written.
    3. First use: shift to wake your Di2 and stand away from other bikes. Otherwise a friend's awake Di2 may be remembered; fix it with 忘記 Di2.
    4. Changing bikes, or replacing the part that holds the Di2's Bluetooth radio (its serial changes): use 忘記 Di2. Only one Di2 is remembered.
    5. A Di2 without a usable serial is picked again every ride, and may be a friend's.
    6. At 25 % or less the cell fills light red, whether or not 區間上色 is on.
    7. Bluetooth is used only while a shown page has the Di2 cell. While the E-TUBE app is connected to the Di2, reads fail until it disconnects.
    8. The Edge 1030 Plus has no Di2 reader (not enough memory). Its on-device list doesn't offer the cell; if it is picked in the phone settings, it shows n/a. The simulator has no Bluetooth, so the cell is always n/a there.
  - **〈設定〉, on-device list:** add 「忘記 Di2」. It appears only when a Di2 is remembered, and is not in the phone settings.
  - **〈安裝到碼表〉:** this version adds the Bluetooth permission. If the field doesn't start after sideloading, restart the Edge.
  - **The name paragraph** (`名稱：Wahoo 是別人的商標…`): add that 「Di2」 is Shimano's trademark. Check the cell label and store text together with the rename and TSS/NP before public release.
  - **〈Di2 藍牙測試版〉:** add one line: the real cell is described under 〈欄位〉. Remove the Di2 Probe field from the data page before using it.
- Modify `docs/privacy-policy-draft.md`: add a `## WahooWind` section.
  - The spec's text, verbatim: 「使用 Di2 電量格時，資料欄位會用藍牙連上附近的 Shimano Di2，讀電量和序號。序號只用來認出你自己的 Di2：碼表上只存由序號算出的代碼，不存序號本身。這些資料都不會傳出碼表。」
  - English: "When you use the Di2 battery cell, the data field connects over Bluetooth to a nearby Shimano Di2 and reads its battery level and serial number. The serial number is only used to recognise your own Di2: the Edge stores a code computed from it, never the serial number itself. None of this leaves the Edge."
- Test: `zoompage/source/tests/SettingsTests.mc`. Add `import Toybox.Application;` if it is missing.

**Interfaces:**
- Consumes: `Di2Build.learned()`, `Di2Build.forget()`, `Di2Reader.forget()` (Task 3); `_di2` in `ZoomPageApp` (Task 4).
- Produces: `ZoomPageApp.forgetDi2()`; `SettingsDelegate.initialize(menu)`.

- [ ] **Step 1: Write the failing test** (SettingsTests.mc):

```monkeyc
(:test)
function forgetDi2ShowsOnlyWhenRemembered(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    Application.Storage.setValue("di2", 12345);
    var shown = new SettingsMenu().findItemById("di2forget");
    Application.Storage.deleteValue("di2");
    var hidden = new SettingsMenu().findItemById("di2forget");
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(shown >= 0);
    Test.assertEqual(hidden, -1);
    return true;
}
```

- [ ] **Step 2: Run T.** Expected: `FAILED` on `forgetDi2ShowsOnlyWhenRemembered` (`shown` is -1).

- [ ] **Step 3: Implement every file change listed above.**

- [ ] **Step 4: Run T, then B.**
  - **T:** `PASSED`, 126 tests, 0 warnings.
  - **B:** 8 × OK, warnings=0.

- [ ] **Step 5: Snapshot** (controller; no git).

---

## Final verification and delivery (controller)

1. **T and B** on the final tree (126 tests; 8 × OK). Repeat Task 3 Step 5's debug-file check.
2. **Memory (M)**, all 8 models.
   - Put a Di2 cell on page 1 of the memprobe copy:
     1. Build the copy by hand, the way `run.sh` does: rsync `zoompage/` without `bin`, link `shared`, run `python3 -I patch.py`.
     2. Write `memprobe-v2-tools/patch_di2.py`, in the same style. After the line `        _fields2 = FieldFormat.DEFAULT_FIELDS_P2;` that patch.py writes, it adds `        _fields1 = FieldFormat.DEFAULT_FIELDS.slice(0, null);` and `        _fields1[4] = FieldFormat.F_DI2;`.
     3. Run `patch_di2.py` on the copy.
     4. Run `run.sh`; it reuses an existing copy.
   - Every model must be ≤ 108,310 B. Report each model, with the change from the Setup baseline (edge1030plus, edge1040) and from the docs/development-notes.zh-TW.md table.
   - Edge 1040 with the on-device menu open at its deepest level (第 2 頁 → 第 1 格; the list is one entry longer now):
     - Measure it the same way as docs/development-notes.zh-TW.md's 69,120 B (2026-12-08). If that method can't be repeated, use the simulator's memory view while the list is open.
     - Drive the simulator with background app tools only.
     - The spec asks for the menu-open case on every model. Measure it on the Edge 1040 only: docs/development-notes.zh-TW.md's table puts the other six reader models within about 1 KB of the Edge 1040 by default.
       - Also measure any model whose default peak comes out more than 2 KB above the Edge 1040's.
       - Say in the records that this is how it was measured.
       - The Edge 1030 Plus simulator has no on-device menu (docs/development-notes.zh-TW.md); its Di2 menu items don't exist anyway.
3. **Simulator** (edge1040):
   - **Screenshot copy:** build a scratch copy the same way, plus two changes:
     - `Di2Flow.percent()` returns 20;
     - `_fields1[1] = FieldFormat.F_DI2`.

     Build it to `zoompage/bin/WahooWindShot-edge1040.prg` and run it.
     - Screenshot it in day and night (Data Fields → Background Color): light red with black text, and dark red with white text.
     - Turn 區間上色 off in the on-device menu, and check the cell still fills.
     - Send both screenshots to the user.
     - Delete the copy and the shot prg afterwards.
   - **Real build:** in Settings → Trigger App Settings, pick "Di2 battery" for a page-1 cell.
     - The label reads `DI2 %` and the cell shows n/a (no Bluetooth in the simulator).
     - "Forget Di2" is not listed, because nothing is remembered.
   - **Background:** Background Events → WahooWind still delivers wind data. The App class grew, and the background process has only 32 KB.
4. **Sideload** `zoompage/bin/WahooWind-edge1040.prg` with libmtp, the same way as 2026-12-09.
   - Don't wrap the MTP tools in `timeout`. Check the size with `mtp-files`.
   - Create the empty log file `GARMIN/APPS/LOGS/<prg name>.TXT`, as was done for the probe (docs/development-notes.zh-TW.md 〈Di2 藍牙測試版〉).
   - Writing to the Edge needs the user's OK. Ask at the plan review.
   - Deleting anything on the Edge (the probe app or its log) needs its own OK.
5. **On the Edge** (the user, on the trainer), following the spec's device steps:
   1. Remove the Di2 Probe field from the data page.
   2. Restart the Edge after the first sideload.
   3. The cell shows n/a. After a shift, a number appears within about 20 s, close to Garmin's gauge. The log says `learned`.
   4. Leave the data page and come back. The log says `same` and the number appears.
   5. The menu now lists Forget Di2. After choosing it, the log shows a first-time pick again and learns again.
   6. Pull the log the way `di2probe-tools/pull-run.sh` does, using the WahooWind log name. Check the pick's RSSI values and that every read ends with a disconnect.
6. **Records:**
   - README memory block, like the 2026-12-09 KJ/TSS one: tests, builds, memory per model.
   - README device results.
