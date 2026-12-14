import sys
def patch(path, pairs):
    s = open(path, encoding="utf-8").read()
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            sys.exit("%s: expected 1 match, found %d for: %s" % (path.rsplit("/", 1)[1], n, old.strip().splitlines()[0]))
        s = s.replace(old, new)
    open(path, "w", encoding="utf-8").write(s)
    print("patched", path.rsplit("/", 1)[1], len(pairs), "edits")

probe, field = sys.argv[1], sys.argv[2]
patch(probe, [
("""//!    the services found, reads every registered characteristic, then disconnects and scans again.
//! Every line""",
"""//!    the services found, reads every registered characteristic, then disconnects and scans again.
//! 4. v3: AGAIN_WAIT seconds after the first good read, connects to the same device once more (round 2)
//!    and reads everything again, to see that a reconnect works and the serial number stays the same.
//!    Serial number and system ID only reach the log as ProbeFmt.idSummary, never as the value.
//! Every line"""),
("""    const RUN_LIMIT = 1200;   // stop scanning after 20 minutes
""",
"""    const RUN_LIMIT = 1200;   // stop scanning after 20 minutes
    const AGAIN_WAIT = 30;    // seconds between the first good read and round 2
    const AGAIN_TRIES = 2;    // round 2 connection attempts
"""),
("""    private var _noBattery as Boolean = false;
""",
"""    private var _noBattery as Boolean = false;
    private var _round as Number = 1;          // 1, or 2 for the reconnect
    private var _again as Number = -1;         // device index waiting for round 2
    private var _againAt as Number = 0;        // seconds; round 2 starts no earlier
    private var _againSeen as Boolean = false; // that device advertised again since round 1 ended
    private var _againTries as Number = 0;
    private var _round2 as Number = 0;         // 0 not yet, 1 done, -1 gave up
"""),
('log("START di2probe v2 ciq="', 'log("START di2probe v3 ciq="'),
("""            } else if (_queue.size() > 0 && inState >= 3) {
                tryNext();
            }""",
"""            } else if (_again >= 0 && _againSeen && secs() >= _againAt && inState >= 3) {
                connect(_again, 2);
            } else if (_queue.size() > 0 && inState >= 3) {
                tryNext();
            }"""),
("""            return s + " B" + battery + "%";""",
"""            return s + " B" + battery + "%" + (_round2 > 0 ? " R2" : (_round2 < 0 ? " R2X" : " R1"));"""),
("""        log("READ " + u.toString() + " st=" + status + " hex=" + ProbeFmt.hex(value) + " txt=" + ProbeFmt.text(value));""",
"""        if (ProbeSetup.isIdentity(u)) {
            log("READ " + u.toString() + " st=" + status + " " + ProbeFmt.idSummary(value));
        } else {
            log("READ " + u.toString() + " st=" + status + " hex=" + ProbeFmt.hex(value) + " txt=" + ProbeFmt.text(value));
        }"""),
("""            _seen[i] = r;
""",
"""            _seen[i] = r;
            if (i == _again) {
                _againSeen = true;
            }
"""),
("""        _queue = _queue.slice(1, null);
        _current = i;
        _attempts[i] += 1;
        log("PAIR #" + i + " try " + _attempts[i] + " " + _names[i] + " conn=" + BluetoothLowEnergy.getAvailableConnectionCount());""",
"""        _queue = _queue.slice(1, null);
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
        log("PAIR #" + i + " round " + round + " try " + tries + " " + _names[i] + " conn=" + BluetoothLowEnergy.getAvailableConnectionCount());"""),
("""        log("DONE #" + _current + (ok ? " ok" : " failed") + (battery == null ? " no battery" : " battery=" + battery));
        if (ok && battery == null) {
            _noBattery = true;
        }
        if (!ok) {
            _fails += 1;
            if (_current >= 0 && _attempts[_current] < MAX_ATTEMPTS && battery == null) {
                _queue.add(_current);
                log("RETRY #" + _current + " later");
            }
        }""",
"""        log("DONE #" + _current + " round " + _round + (ok ? " ok" : " failed") + (battery == null ? " no battery" : " battery=" + battery));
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
        }"""),
])
patch(field, [
("""//! F = failed connection attempts, PAIR / READ = connecting / reading, END = stopped after 20 minutes.""",
"""//! F = failed connection attempts, PAIR / READ = connecting / reading, END = stopped after 20 minutes.
//! After a battery value: R1 = waiting for the reconnect, R2 = reconnect read done, R2X = it gave up."""),
])
