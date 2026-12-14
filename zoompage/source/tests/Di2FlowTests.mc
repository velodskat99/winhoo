import Toybox.Lang;
import Toybox.Test;

//! Di2Flow, the pure state machine behind the Di2 battery cell, driven with fake devices and a fake store.
//! Times are System.getTimer() values in ms. Helpers are plain functions, not (:test) (see Di2Tests.mc).

//! Scan result stand-in: two FakeDevs are the same device when their ids match.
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

function snA() as ByteArray {                       // "SN12345678": code -237104356
    return [0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38]b;
}

function snB() as ByteArray {                       // another Di2's serial
    return [0x4b, 0x37, 0x32, 0x41, 0x30, 0x39, 0x31, 0x34, 0x42, 0x35, 0x58]b;
}

function drain(f as Di2Flow) as Array<Number> {
    var out = [] as Array<Number>;
    for (var c = f.take(); c != Di2Cmd.NONE; c = f.take()) {
        out.add(c);
    }
    return out;
}

//! True when the commands queued since the last drain are exactly `want`.
function cmdsAre(f as Di2Flow, want as Array<Number>) as Boolean {
    return sameList(drain(f), want);
}

function noCmds(f as Di2Flow) as Boolean {
    return drain(f).size() == 0;
}

//! A flow that has registered and is scanning. Its scan round started at 100 ms.
function scanningFlow(store as FakeStore) as Di2Flow {
    var f = new Di2Flow(store);
    f.sync(true, 0);
    f.registered(true, 100);
    drain(f);
    return f;
}

//! One good read of `dev`, starting while scanning: seen at t, picked at t + 5000 (or at once when
//! locked), connected at t + 6000, serial at t + 6100, battery at t + 6200. Then 30 min wait from t + 6200.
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
    Test.assert(cmdsAre(f, [Di2Cmd.DISCONNECT]));   // unpair it: the system keeps searching for a paired
                                                    // device and reconnects it (unpairDevice docs)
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
