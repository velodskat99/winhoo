import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

enum ProbeState {
    ST_REG,   // registering the profiles
    ST_SCAN,  // scanning for adverts
    ST_PAIR,  // waiting for a candidate to connect
    ST_READ,  // reading the registered characteristics
    ST_END    // stopped after RUN_LIMIT
}

//! Throwaway Bluetooth probe for a Shimano Di2.
//! 1. Registers two profiles (see ProbeSetup): Battery (180f) and Device Information (180a).
//!    Connect IQ only shows services and characteristics that were registered first.
//! 2. Scans and logs the first advert of every device (up to MAX_DEVICES), and every new advert
//!    payload of a Shimano-looking device (it may carry battery or gear).
//!    Shimano-looking: a Shimano name or advert text, or Shimano's Bluetooth company ID (0x044a) in
//!    the manufacturer data. On the Edge the Di2 advertised with no name, only that company ID.
//! 3. Connects to each Shimano-looking device (up to MAX_ATTEMPTS times while connecting fails), logs
//!    the services found, reads every registered characteristic, then disconnects and scans again.
//! 4. v3: AGAIN_WAIT seconds after the first good read, connects to the same device once more (round 2)
//!    and reads everything again, to see that a reconnect works and the serial number stays the same.
//!    Serial number and system ID only reach the log as ProbeFmt.idSummary, never as the value.
//! Every line goes to System.println: a sideloaded app writes it to GARMIN/APPS/LOGS/<prg name>.TXT
//! when that file exists. Nothing is ever written to the other device; bonding is never requested.
class Probe extends BluetoothLowEnergy.BleDelegate {
    const MAX_DEVICES = 30;   // devices logged when first seen
    const MAX_EXTRA = 10;     // Shimano-looking devices still taken once the list is full
    const MAX_ADVERTS = 20;   // distinct advert payloads logged per Shimano-looking device
    const MAX_ATTEMPTS = 3;   // connection attempts per device when a connection fails
    const BATCH_LIMIT = 60;   // scan results handled per callback; the rest come round again
    const REG_WAIT = 10;      // seconds
    const PAIR_WAIT = 25;
    const READ_WAIT = 15;
    const RUN_LIMIT = 1200;   // stop scanning after 20 minutes
    const AGAIN_WAIT = 30;    // seconds between the first good read and round 2
    const AGAIN_TRIES = 2;    // round 2 connection attempts

    var battery as Number or Null = null;

    private var _t0 as Number;
    private var _state as ProbeState = ST_REG;
    private var _since as Number = 0;
    private var _regDone as Number = 0;
    private var _batChr as Uuid;
    private var _seen as Array<ScanResult> = [];
    private var _names as Array<String> = [];
    private var _adverts as Array<Array<String> > = [];
    private var _isCand as Array<Boolean> = [];
    private var _attempts as Array<Number> = [];
    private var _queue as Array<Number> = [];
    private var _candCount as Number = 0;
    private var _fails as Number = 0;
    private var _current as Number = -1;
    private var _device as Device or Null = null;
    private var _reads as Array<Characteristic> = [];
    private var _noBattery as Boolean = false;
    private var _round as Number = 1;          // 1, or 2 for the reconnect
    private var _again as Number = -1;         // device index waiting for round 2
    private var _againAt as Number = 0;        // seconds; round 2 starts no earlier
    private var _againSeen as Boolean = false; // that device advertised again since round 1 ended
    private var _againTries as Number = 0;
    private var _round2 as Number = 0;         // 0 not yet, 1 done, -1 gave up

    function initialize() {
        BleDelegate.initialize();
        _t0 = System.getTimer();
        _batChr = ProbeSetup.sig("2a19");
    }

    function start() as Void {
        var ds = System.getDeviceSettings();
        log("START di2probe v3 ciq=" + ds.monkeyVersion + " fw=" + ds.firmwareVersion
            + " conn=" + BluetoothLowEnergy.getAvailableConnectionCount());
        setState(ST_REG);
        registerNext();
    }

    function stop() as Void {
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
            var d = _device;
            if (d != null) {
                BluetoothLowEnergy.unpairDevice(d);
            }
        } catch (e) {
            log("STOP ex " + e.getErrorMessage());
        }
        log("STOP");
    }

    //! Once a second from compute(): timeouts and the next connection attempt.
    function tick() as Void {
        var inState = secs() - _since;
        if (_state == ST_REG) {
            if (inState >= REG_WAIT) {
                log("REG timeout");
                startScan();
            }
        } else if (_state == ST_SCAN) {
            if (secs() >= RUN_LIMIT) {
                setState(ST_END);
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
                log("END time limit");
            } else if (_again >= 0 && _againSeen && secs() >= _againAt && inState >= 3) {
                connect(_again, 2);
            } else if (_queue.size() > 0 && inState >= 3) {
                tryNext();
            }
        } else if (_state == ST_PAIR) {
            if (inState >= PAIR_WAIT) {
                log("PAIR timeout");
                finishCandidate(false);
            }
        } else if (_state == ST_READ) {
            if (inState >= READ_WAIT) {
                log("READ timeout");
                finishCandidate(false);
            }
        }
    }

    function status() as String {
        if (_state == ST_REG) {
            return "REG";
        }
        var s = "S" + _seen.size() + " C" + _candCount;
        if (battery != null) {
            return s + " B" + battery + "%" + (_round2 > 0 ? " R2" : (_round2 < 0 ? " R2X" : " R1"));
        }
        if (_state == ST_PAIR) {
            return s + " PAIR";
        }
        if (_state == ST_READ) {
            return s + " READ";
        }
        if (_noBattery) {
            s += " NO";
        }
        if (_fails > 0) {
            s += " F" + _fails;
        }
        return _state == ST_END ? s + " END" : s;
    }

    function onProfileRegister(uuid as Uuid, status as Status) as Void {
        log("REG " + uuid.toString() + " st=" + status);
        _regDone += 1;
        if (_state == ST_REG) {
            registerNext();
        }
    }

    function onScanStateChange(scanState as ScanState, status as Status) as Void {
        log("SCANSTATE " + scanState + " st=" + status);
    }

    function onScanResults(scanResults as Iterator) as Void {
        if (_state == ST_END) {
            return;
        }
        var n = 0;
        for (var r = scanResults.next(); r != null && n < BATCH_LIMIT; r = scanResults.next()) {
            if (r instanceof ScanResult) {
                note(r);
                n += 1;
            }
        }
    }

    function onConnectedStateChanged(device as Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        var name = device.getName();
        log("CONN st=" + state + " name=" + (name == null ? "-" : name));
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            if (_state == ST_PAIR) {
                startReads(device);
            }
        } else if (_state == ST_PAIR || _state == ST_READ) {
            finishCandidate(false);
        }
    }

    function onCharacteristicRead(characteristic as Characteristic, status as Status, value as ByteArray) as Void {
        var u = characteristic.getUuid();
        if (ProbeSetup.isIdentity(u)) {
            log("READ " + u.toString() + " st=" + status + " " + ProbeFmt.idSummary(value));
        } else {
            log("READ " + u.toString() + " st=" + status + " hex=" + ProbeFmt.hex(value) + " txt=" + ProbeFmt.text(value));
        }
        if (status == BluetoothLowEnergy.STATUS_SUCCESS && u.equals(_batChr) && value.size() > 0) {
            battery = value[0];
            log("BATTERY " + battery + "%");
        }
        if (_state == ST_READ) {
            readNext();
        }
    }

    function onEncryptionStatus(device as Device, status as Status) as Void {
        log("ENCRYPTION st=" + status);
    }

    private function registerNext() as Void {
        var profiles = ProbeSetup.profiles();
        try {
            if (_regDone < profiles.size()) {
                BluetoothLowEnergy.registerProfile(profiles[_regDone]);
            } else {
                startScan();
            }
        } catch (e) {
            log("REG ex " + e.getErrorMessage());
            _regDone += 1;
            registerNext();
        }
    }

    private function startScan() as Void {
        setState(ST_SCAN);
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
    }

    //! Keeps per-result work small: scan batches can be large and the watchdog counts every step.
    private function note(r as ScanResult) as Void {
        var name = r.getDeviceName();
        var i = indexOf(r);
        if (i >= 0) {
            _seen[i] = r;
            if (i == _again) {
                _againSeen = true;
            }
            if (name != null && !name.equals(_names[i])) {
                _names[i] = name;
                log("NAME #" + i + " " + name);
                if (!_isCand[i] && ProbeFmt.looksShimano(name, "")) {
                    markCandidate(i);
                }
            }
            if (_isCand[i] && _adverts[i].size() < MAX_ADVERTS) {
                var hex = ProbeFmt.hex(r.getRawData());
                if (_adverts[i].indexOf(hex) < 0) {
                    _adverts[i].add(hex);
                    log("ADV+ #" + i + " rssi=" + r.getRssi() + " raw=" + hex);
                }
            }
            return;
        }
        var raw = r.getRawData();
        var cand = ProbeFmt.isCandidate(name, ProbeFmt.text(raw), companies(r));
        var n = _seen.size();
        if (n >= MAX_DEVICES && (n >= MAX_DEVICES + MAX_EXTRA || !cand)) {
            return;
        }
        var hex = ProbeFmt.hex(raw);
        _seen.add(r);
        _names.add(name == null ? "" : name);
        _adverts.add([hex]);
        _isCand.add(false);
        _attempts.add(0);
        log("ADV #" + n + " " + describe(r, hex));
        if (cand) {
            markCandidate(n);
        }
    }

    //! The Bluetooth company IDs in the advert's manufacturer data.
    private function companies(r as ScanResult) as Array<Number> {
        var ids = [] as Array<Number>;
        var mfr = r.getManufacturerSpecificDataIterator();
        for (var m = mfr.next(); m != null; m = mfr.next()) {
            if (m instanceof Dictionary) {
                var cid = m[:companyId];
                if (cid instanceof Number) {
                    ids.add(cid);
                }
            }
        }
        return ids;
    }

    private function markCandidate(i as Number) as Void {
        _isCand[i] = true;
        _candCount += 1;
        _queue.add(i);
        log("CAND #" + i);
    }

    private function indexOf(r as ScanResult) as Number {
        for (var i = 0; i < _seen.size(); i++) {
            if (r.isSameDevice(_seen[i])) {
                return i;
            }
        }
        return -1;
    }

    private function describe(r as ScanResult, hex as String) as String {
        var name = r.getDeviceName();
        var s = "rssi=" + r.getRssi() + " name=" + (name == null ? "-" : name) + " app=" + r.getAppearance() + " uuids=";
        var uuids = r.getServiceUuids();
        var sep = "";
        for (var u = uuids.next(); u != null; u = uuids.next()) {
            if (u instanceof Uuid) {
                s += sep + u.toString();
                var data = r.getServiceData(u) as ByteArray or Null;
                if (data != null) {
                    s += "{" + ProbeFmt.hex(data) + "}";
                }
                sep = ",";
            }
        }
        s += " mfr=";
        sep = "";
        var mfr = r.getManufacturerSpecificDataIterator();
        for (var m = mfr.next(); m != null; m = mfr.next()) {
            if (m instanceof Dictionary) {
                var cid = m[:companyId];
                var data = m[:data];
                s += sep + (cid instanceof Number ? cid.format("%04x") : "?") + ":"
                    + (data instanceof ByteArray ? ProbeFmt.hex(data) : "-");
                sep = ",";
            }
        }
        return s + " raw=" + hex + " txt=" + ProbeFmt.text(r.getRawData());
    }

    private function tryNext() as Void {
        var i = _queue[0];
        _queue = _queue.slice(1, null);
        connect(i, 1);
    }

    //! round 1: a queued candidate; round 2: the reconnect to the device read first.
    private function connect(i as Number, round as Number) as Void {
        _current = i;
        _round = round;
        var tries = 0;
        if (round == 1) {
            _attempts[i] += 1;
            tries = _attempts[i];
        } else {
            _againTries += 1;
            tries = _againTries;
        }
        log("PAIR #" + i + " round " + round + " try " + tries + " " + _names[i] + " conn=" + BluetoothLowEnergy.getAvailableConnectionCount());
        var d = null;
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
            d = BluetoothLowEnergy.pairDevice(_seen[i]);
        } catch (e) {
            log("PAIR ex " + e.getErrorMessage());
        }
        _device = d;
        if (d == null) {
            log("PAIR failed");
            finishCandidate(false);
            return;
        }
        setState(ST_PAIR);
    }

    private function startReads(device as Device) as Void {
        setState(ST_READ);
        _reads = [];
        var any = false;
        var services = device.getServices();
        for (var s = services.next(); s != null; s = services.next()) {
            if (s instanceof Service) {
                any = true;
                log("SVC " + s.getUuid().toString());
                var chars = s.getCharacteristics();
                for (var c = chars.next(); c != null; c = chars.next()) {
                    if (c instanceof Characteristic) {
                        log("CHR " + c.getUuid().toString());
                        _reads.add(c);
                    }
                }
            }
        }
        if (!any) {
            log("NO registered services");
        }
        readNext();
    }

    private function readNext() as Void {
        while (_reads.size() > 0) {
            var c = _reads[0];
            _reads = _reads.slice(1, null);
            try {
                c.requestRead();
                return;
            } catch (e) {
                log("READ ex " + c.getUuid().toString() + " " + e.getErrorMessage());
            }
        }
        finishCandidate(true);
    }

    //! ok: connected and went through every read. A failed attempt goes back in the queue until
    //! MAX_ATTEMPTS (the Di2 may have gone back to sleep); tick() waits 3 s of scanning first.
    private function finishCandidate(ok as Boolean) as Void {
        log("DONE #" + _current + " round " + _round + (ok ? " ok" : " failed") + (battery == null ? " no battery" : " battery=" + battery));
        if (!ok) {
            _fails += 1;
        }
        if (_round == 1) {
            if (ok && battery == null) {
                _noBattery = true;
            }
            if (!ok && _current >= 0 && _attempts[_current] < MAX_ATTEMPTS && battery == null) {
                _queue.add(_current);
                log("RETRY #" + _current + " later");
            }
            if (ok && battery != null && _again < 0 && _round2 == 0) {
                _again = _current;
                _againAt = secs() + AGAIN_WAIT;
                _againSeen = false;
                log("AGAIN #" + _current + " in " + AGAIN_WAIT + " s");
            }
        } else if (ok) {
            _round2 = 1;
            _again = -1;
            log("ROUND2 ok");
        } else if (_againTries < AGAIN_TRIES) {
            _againAt = secs() + 10;
            _againSeen = false;
            log("ROUND2 retry later");
        } else {
            _round2 = -1;
            _again = -1;
            log("ROUND2 gave up");
        }
        var d = _device;
        _device = null;
        _reads = [];
        if (d != null) {
            try {
                BluetoothLowEnergy.unpairDevice(d);
            } catch (e) {
                log("UNPAIR ex " + e.getErrorMessage());
            }
        }
        startScan();
    }

    private function setState(state as ProbeState) as Void {
        _state = state;
        _since = secs();
    }

    private function secs() as Number {
        return (System.getTimer() - _t0) / 1000;
    }

    private function log(msg as String) as Void {
        System.println(secs() + " " + msg);
    }
}
