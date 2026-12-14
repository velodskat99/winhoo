import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

//! Commands Di2Flow queues for Di2Reader to run.
module Di2Cmd {
    enum {
        NONE,
        REGISTER,
        SCAN_ON,
        SCAN_OFF,
        CONNECT,
        READ_SERIAL,
        READ_BATTERY,
        DISCONNECT
    }
}

//! When and what to read from the Di2: picking, learning, locking, skipping and timeouts.
//! It makes no Bluetooth calls: it queues Di2Cmd commands, which Di2Reader takes and runs.
//! `now` is System.getTimer() in ms. Times are compared as differences, so the timer may wrap around.
//! Log lines start with "DI2 " and never contain the serial number or the code.
class Di2Flow {
    const OFF = 0;              // no shown page has the Di2 cell
    const REG = 1;              // registering the two profiles
    const DEAD = 2;             // registration failed: no Bluetooth for the rest of the run
    const WAIT = 3;             // waiting before the next scan
    const SCAN = 4;
    const CONN = 5;             // connecting to _target
    const SERIAL = 6;           // reading the serial number
    const BATT = 7;             // reading the battery level

    const WINDOW = 5000;        // candidate window, from the first candidate seen
    const ROUND = 60000;        // longest scan
    const PAUSE = 60000;        // after a round that found nothing, before a Di2 is locked
    const CONNECT_MAX = 25000;
    const READ_MAX = 10000;     // each read
    const AFTER_READ = 1800000; // 30 min
    const RETRY = 120000;       // after a failure
    const WINDOW_MAX = 16;      // devices in one window
    const SKIP_MAX = 10;

    private var _store as Di2Store;
    private var _state as Number;
    private var _on as Boolean;
    private var _registered as Boolean;
    private var _t as Number;                   // start of the current round, wait, connection or read
    private var _wait as Number;                // length of the current wait
    private var _winStart as Number or Null;    // null: no window open
    private var _winDevs as Array<Object>;      // newest ScanResult of each device in the window
    private var _winSum as Array<Number>;       // RSSI sum and count per device
    private var _winCount as Array<Number>;
    private var _queue as Array<Object>;        // devices to try after _target
    private var _target as Object or Null;      // the device of the last CONNECT
    private var _lock as Object or Null;        // the Di2 read this run
    private var _skips as Array<Object>;        // other riders' Di2s, and Di2s without a battery service
    private var _learning as Boolean;           // nothing was remembered when the serial was read
    private var _pending as Number or Null;     // code to remember after a good battery read
    private var _percent as Number or Null;
    private var _cmds as Array<Number>;

    function initialize(store as Di2Store) {
        _store = store;
        _state = OFF;
        _on = false;
        _registered = false;
        _t = 0;
        _wait = 0;
        _winStart = null;
        _winDevs = [] as Array<Object>;
        _winSum = [] as Array<Number>;
        _winCount = [] as Array<Number>;
        _queue = [] as Array<Object>;
        _target = null;
        _lock = null;
        _skips = [] as Array<Object>;
        _learning = false;
        _pending = null;
        _percent = null;
        _cmds = [] as Array<Number>;
    }

    //! Whether a shown page has the Di2 cell. Repeating the current value does nothing.
    function sync(on as Boolean, now as Number) as Void {
        if (on == _on) {
            return;
        }
        _on = on;
        if (on) {
            if (_state == OFF) {
                if (_registered) {
                    scan(now);
                } else {
                    _cmds.add(Di2Cmd.REGISTER);
                    _state = REG;
                }
            }
        } else if (_state == SCAN) {
            _cmds.add(Di2Cmd.SCAN_OFF);
            off();
        } else if (busy()) {
            _cmds.add(Di2Cmd.DISCONNECT);
            off();
        } else if (_state == WAIT) {
            off();
        }
    }

    //! Both profiles registered (true), or either failed (false).
    function registered(ok as Boolean, now as Number) as Void {
        if (_state != REG) {
            return;
        }
        if (!ok) {
            System.println("DI2 register fail");
            _state = DEAD;
            return;
        }
        _registered = true;
        if (_on) {
            scan(now);
        } else {
            _state = OFF;
        }
    }

    //! A candidate advert. dev is its ScanResult.
    function seen(dev as Object, rssi as Number, now as Number) as Void {
        if (_state != SCAN || find(_skips, dev) >= 0) {
            return;
        }
        var lock = _lock;
        if (lock != null) {
            if (same(dev, lock)) {
                connect(dev, now);
            }
            return;
        }
        if (_winStart == null) {
            _winStart = now;
        }
        var i = find(_winDevs, dev);
        if (i >= 0) {
            _winDevs[i] = dev;
            _winSum[i] += rssi;
            _winCount[i] += 1;
        } else if (_winDevs.size() < WINDOW_MAX) {
            _winDevs.add(dev);
            _winSum.add(rssi);
            _winCount.add(1);
        }
    }

    //! The connection to the target is up. hasBattery: it has the battery level characteristic.
    function connected(hasBattery as Boolean, now as Number) as Void {
        if (_state != CONN) {
            return;
        }
        if (hasBattery) {
            _cmds.add(Di2Cmd.READ_SERIAL);
            _state = SERIAL;
            _t = now;
        } else {
            _cmds.add(Di2Cmd.DISCONNECT);
            skipAndNext(now);
        }
    }

    //! The serial number read. ok with a null serial: the device has no serial characteristic.
    function serialRead(ok as Boolean, serial as ByteArray or Null, now as Number) as Void {
        if (_state != SERIAL) {
            return;
        }
        if (!ok) {
            System.println("DI2 serial fail");
            fail(now);
            return;
        }
        var code = Di2Id.code(serial);
        var stored = _store.load();
        _learning = stored == null;
        _pending = code;
        if (stored != null) {
            if (code != stored) {
                System.println(code == null ? "DI2 serial none" : "DI2 serial other");
                _cmds.add(Di2Cmd.DISCONNECT);
                skipAndNext(now);
                return;
            }
            System.println("DI2 serial same");
        }
        _cmds.add(Di2Cmd.READ_BATTERY);
        _state = BATT;
        _t = now;
    }

    //! The battery level read: byte 0 of 2A19.
    function batteryRead(ok as Boolean, level as Number or Null, now as Number) as Void {
        if (_state != BATT) {
            return;
        }
        if (!ok || !inRange(level)) {
            System.println("DI2 batt fail");
            fail(now);
            return;
        }
        System.println("DI2 batt " + level);
        _percent = level;
        if (_learning) {
            var code = _pending;
            var kept = code != null ? _store.save(code) : false;
            System.println(kept ? "DI2 serial learned" : "DI2 serial none");
        }
        _learning = false;
        _pending = null;
        _lock = _target;
        _cmds.add(Di2Cmd.DISCONNECT);
        waitFor(now, AFTER_READ);
    }

    //! The link ended without a DISCONNECT command: pairing failed or the link was lost. Still queues
    //! DISCONNECT, so the reader unpairs the device: the system keeps searching for a paired device and
    //! reconnects it.
    function disconnected(now as Number) as Void {
        if (busy()) {
            fail(now);
        }
    }

    //! Forget Di2: forgets the code, the lock, the skip list and the value, and picks again.
    function forget(now as Number) as Void {
        _store.clear();
        _lock = null;
        _skips = [] as Array<Object>;
        _learning = false;
        _pending = null;
        _percent = null;
        if (busy()) {
            _cmds.add(Di2Cmd.DISCONNECT);
            scan(now);
        } else if (_state == SCAN || _state == WAIT) {
            scan(now);
        }
    }

    //! Once a second.
    function tick(now as Number) as Void {
        if (_state == SCAN) {
            var start = _winStart;
            if (start != null && now - start >= WINDOW) {
                pick(now);
                if (_state != SCAN) {
                    return;
                }
            }
            if (now - _t >= ROUND) {
                var locked = _lock != null;
                if (locked) {
                    System.println("DI2 locked not seen");
                }
                _cmds.add(Di2Cmd.SCAN_OFF);
                waitFor(now, locked ? RETRY : PAUSE);
            }
        } else if (_state == WAIT) {
            if (now - _t >= _wait) {
                scan(now);
            }
        } else if (_state == CONN) {
            if (now - _t >= CONNECT_MAX) {
                System.println("DI2 timeout");
                fail(now);
            }
        } else if (_state == SERIAL || _state == BATT) {
            if (now - _t >= READ_MAX) {
                System.println("DI2 timeout");
                fail(now);
            }
        }
    }

    //! The next queued command, or Di2Cmd.NONE.
    function take() as Number {
        if (_cmds.size() == 0) {
            return Di2Cmd.NONE;
        }
        var c = _cmds[0];
        _cmds = _cmds.slice(1, null);
        return c;
    }

    //! The device the last CONNECT is for.
    function target() as Object or Null {
        return _target;
    }

    //! The last good battery reading this run, or null.
    function percent() as Number or Null {
        return _percent;
    }

    //! Picks from the window that just closed: connect to the first device to try, queue the rest.
    private function pick(now as Number) as Void {
        var avgs = [] as Array<Number>;
        for (var i = 0; i < _winDevs.size(); i++) {
            avgs.add(_winSum[i] / _winCount[i]);
        }
        var devs = _winDevs;
        clearWindow();
        var order = Di2Pick.order(avgs, _store.load() != null);
        var sorted = Di2Pick.byStrength(avgs);
        var line = "DI2 pick";
        for (var k = 0; k < sorted.size(); k++) {
            line += " " + avgs[sorted[k]];
        }
        System.println(line + " try " + order.size());
        if (order.size() == 0) {
            return;
        }
        _queue = [] as Array<Object>;
        for (var m = 1; m < order.size(); m++) {
            _queue.add(devs[order[m]]);
        }
        connect(devs[order[0]], now);
    }

    //! Skips the target for the rest of the run, then connects to the next queued device or scans.
    private function skipAndNext(now as Number) as Void {
        var dev = _target;
        if (dev != null) {
            _skips.add(dev);
            if (_skips.size() > SKIP_MAX) {
                _skips = _skips.slice(1, null);
            }
            var lock = _lock;
            if (lock != null) {
                if (same(dev, lock)) {
                    _lock = null;
                }
            }
        }
        if (_queue.size() > 0) {
            var nextDev = _queue[0];
            _queue = _queue.slice(1, null);
            connect(nextDev, now);
        } else {
            scan(now);
        }
    }

    private function connect(dev as Object, now as Number) as Void {
        _target = dev;
        _cmds.add(Di2Cmd.CONNECT);
        _state = CONN;
        _t = now;
    }

    //! A new scan round.
    private function scan(now as Number) as Void {
        _cmds.add(Di2Cmd.SCAN_ON);
        _state = SCAN;
        _t = now;
        clearWindow();
        _queue = [] as Array<Object>;
    }

    //! A failed connection or read: disconnect, try again in 2 min.
    private function fail(now as Number) as Void {
        _cmds.add(Di2Cmd.DISCONNECT);
        waitFor(now, RETRY);
    }

    private function waitFor(now as Number, length as Number) as Void {
        _state = WAIT;
        _t = now;
        _wait = length;
        clearWindow();
        _queue = [] as Array<Object>;
    }

    private function off() as Void {
        _state = OFF;
        clearWindow();
        _queue = [] as Array<Object>;
    }

    private function clearWindow() as Void {
        _winStart = null;
        _winDevs = [] as Array<Object>;
        _winSum = [] as Array<Number>;
        _winCount = [] as Array<Number>;
    }

    private function busy() as Boolean {
        return _state == CONN || _state == SERIAL || _state == BATT;
    }

    private function inRange(level as Number or Null) as Boolean {
        if (level == null) {
            return false;
        }
        return level >= 0 && level <= 100;
    }

    //! Index of dev in list, or -1.
    private function find(list as Array<Object>, dev as Object) as Number {
        for (var i = 0; i < list.size(); i++) {
            if (same(list[i], dev)) {
                return i;
            }
        }
        return -1;
    }

    //! ScanResult.isSameDevice. The cast is compile-time only: the tests pass objects with their own
    //! isSameDevice.
    private function same(a as Object, b as Object) as Boolean {
        return (a as BluetoothLowEnergy.ScanResult).isSameDevice(b as BluetoothLowEnergy.ScanResult);
    }
}
