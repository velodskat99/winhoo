import Toybox.Lang;
import Toybox.Math;

//! Mean of the last three compute() power samples (about 3 s). Gaps (null) are skipped.
class PowerAverager {
    private var _ring as Array<Number or Null> = [null, null, null] as Array<Number or Null>;
    private var _next as Number = 0;

    function initialize() {
    }

    function add(watts as Number or Null) as Void {
        _ring[_next] = watts;
        _next = (_next + 1) % 3;
    }

    function value() as Number or Null {
        var sum = 0;
        var n = 0;
        for (var i = 0; i < 3; i++) {
            var w = _ring[i];
            if (w != null) {
                sum += w;
                n++;
            }
        }
        return n == 0 ? null : (sum.toFloat() / n + 0.5).toNumber();
    }
}

//! Grade from altitude and distance: a new reading every 20 m of riding, smoothed (EMA 0.5)
//! and clamped to +/-40 %. Nothing below 5 km/h; a stop restarts the segment.
class GradeCalc {
    private const MIN_SPEED_MPS = 1.39;
    private const SEGMENT_M = 20.0;
    private const ALPHA = 0.5;
    private const LIMIT = 40.0;

    private var _anchorD as Float or Null = null;
    private var _anchorA as Float = 0.0;
    private var _grade as Float or Null = null;
    private var _moving as Boolean = false;

    function initialize() {
    }

    function update(distM as Numeric or Null, altM as Numeric or Null, speedMps as Numeric or Null) as Void {
        if (distM == null || altM == null || speedMps == null || speedMps < MIN_SPEED_MPS) {
            _moving = false;
            _anchorD = null;
            return;
        }
        _moving = true;
        var d = distM.toFloat();
        var a = altM.toFloat();
        var anchor = _anchorD;
        if (anchor == null) {
            _anchorD = d;
            _anchorA = a;
            return;
        }
        var run = d - anchor;
        if (run < SEGMENT_M) {
            return;
        }
        var raw = (a - _anchorA) / run * 100.0;
        var prev = _grade;
        _grade = prev == null ? raw : ALPHA * raw + (1.0 - ALPHA) * prev;
        _anchorD = d;
        _anchorA = a;
    }

    //! Whole percent, or null while stopped or before the first 20 m.
    function value() as Number or Null {
        var g = _grade;
        if (!_moving || g == null) {
            return null;
        }
        if (g > LIMIT) {
            g = LIMIT;
        } else if (g < -LIMIT) {
            g = -LIMIT;
        }
        return g >= 0 ? (g + 0.5).toNumber() : -((-g + 0.5).toNumber());
    }
}

//! Lap time and the lap's average power and heart rate. Sums grow only while the timer runs;
//! a zero reading counts, a missing one (null) does not.
class LapStats {
    private var _start as Number or Null = null;
    private var _last as Number or Null = null;
    private var _powerSum as Number = 0;
    private var _powerN as Number = 0;
    private var _hrSum as Number = 0;
    private var _hrN as Number = 0;

    function initialize() {
    }

    function sample(timerMs as Number or Null, running as Boolean, watts as Number or Null, hr as Number or Null) as Void {
        if (timerMs != null) {
            _last = timerMs;
            if (_start == null) {
                _start = timerMs;
            }
        }
        if (!running) {
            return;
        }
        if (watts != null) {
            _powerSum += watts;
            _powerN++;
        }
        if (hr != null) {
            _hrSum += hr;
            _hrN++;
        }
    }

    //! Starts a new lap at timerMs, or at the last sampled timer value when null.
    function lap(timerMs as Number or Null) as Void {
        _start = timerMs != null ? timerMs : _last;
        clearSums();
    }

    function reset() as Void {
        _start = null;
        _last = null;
        clearSums();
    }

    function timeMs(timerMs as Number or Null) as Number or Null {
        var start = _start;
        if (timerMs == null || start == null) {
            return null;
        }
        var t = timerMs - start;
        return t < 0 ? 0 : t;
    }

    function avgPower() as Number or Null {
        return _powerN == 0 ? null : (_powerSum.toFloat() / _powerN + 0.5).toNumber();
    }

    function avgHr() as Number or Null {
        return _hrN == 0 ? null : (_hrSum.toFloat() / _hrN + 0.5).toNumber();
    }

    private function clearSums() as Void {
        _powerSum = 0;
        _powerN = 0;
        _hrSum = 0;
        _hrN = 0;
    }
}

//! Normalized power: 30-sample rolling mean of power, each mean raised to the 4th power and
//! averaged over the ride, then the 4th root. Sample once per second while the timer runs.
class NpCalc {
    private const WINDOW = 30;

    private var _ring as Array<Number> = new [30] as Array<Number>;
    private var _next as Number = 0;
    private var _filled as Number = 0;
    private var _winSum as Number = 0;
    private var _sum as Double = 0.0d;
    private var _count as Number = 0;

    function initialize() {
        reset();
    }

    function sample(running as Boolean, watts as Number or Null) as Void {
        if (!running || watts == null) {
            return;
        }
        if (_filled == WINDOW) {
            _winSum -= _ring[_next];
        } else {
            _filled++;
        }
        _ring[_next] = watts;
        _winSum += watts;
        _next = (_next + 1) % WINDOW;
        if (_filled == WINDOW) {
            var m = _winSum.toDouble() / WINDOW;
            _sum += m * m * m * m;
            _count++;
        }
    }

    function value() as Number or Null {
        if (_count == 0) {
            return null;
        }
        var root = Math.sqrt(Math.sqrt(_sum / _count));
        return (root + 0.5).toNumber();
    }

    function reset() as Void {
        for (var i = 0; i < WINDOW; i++) {
            _ring[i] = 0;
        }
        _next = 0;
        _filled = 0;
        _winSum = 0;
        _sum = 0.0d;
        _count = 0;
    }
}

//! Spots a timer that runs backwards, i.e. a reset that came without onTimerReset.
class TimerWatch {
    function initialize() {
    }

    private var _prev as Number or Null = null;

    //! True when timerMs is lower than the previous reading. Null readings are ignored; an equal one
    //! (timer paused) is not backwards.
    function wentBackwards(timerMs as Number or Null) as Boolean {
        if (timerMs == null) {
            return false;
        }
        var prev = _prev;
        _prev = timerMs;
        return prev != null && timerMs < prev;
    }
}

//! Work: power times timer time, added up while the timer runs. Sample on every compute().
class WorkCalc {
    private var _joules as Float = 0.0;
    private var _prev as Number or Null = null;
    private var _seen as Boolean = false;

    function initialize() {
    }

    //! Adds watts over the timer time since the last reading. A paused timer stands still, so it adds
    //! nothing; after a timer that went back, counting goes on from the new reading.
    function sample(timerMs as Number or Null, running as Boolean, watts as Number or Null) as Void {
        if (watts != null) {
            _seen = true;
        }
        if (timerMs == null) {
            return;
        }
        var prev = _prev;
        _prev = timerMs;
        if (running && watts != null && prev != null && timerMs > prev) {
            _joules += watts.toFloat() * (timerMs - prev) / 1000;
        }
    }

    //! Whole kilojoules, or null until the first power reading.
    function kj() as Number or Null {
        return _seen ? (_joules / 1000 + 0.5).toNumber() : null;
    }

    function reset() as Void {
        _joules = 0.0;
        _prev = null;
        _seen = false;
    }
}

//! Training stress score: hours of timer time × (NP / FTP)² × 100.
module Tss {
    //! Rounded score, or null without NP or timer time, or when FTP is not set (0).
    function score(np as Number or Null, timerMs as Number or Null, ftp as Number) as Number or Null {
        if (np == null || timerMs == null || ftp <= 0) {
            return null;
        }
        var f = np.toFloat() / ftp;
        return (timerMs / 3600000.0 * f * f * 100 + 0.5).toNumber();
    }
}
