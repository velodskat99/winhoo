import Toybox.Lang;
import Toybox.Test;

//! Work (kJ) and training stress score.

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
function work200WattsFor300Seconds(logger as Logger) as Boolean {
    var w = new WorkCalc();
    w.sample(0, true, 200);
    for (var t = 1000; t <= 300000; t += 1000) {
        w.sample(t, true, 200);
    }
    Test.assertEqual(w.kj(), 60);            // 200 W × 300 s = 60 kJ
    w.sample(300000, false, 400);            // paused: nothing added
    w.sample(300000, false, 400);
    Test.assertEqual(w.kj(), 60);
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
    var p = new WorkCalc();
    p.sample(0, false, 150);
    Test.assertEqual(p.kj(), 0);             // power meter on, timer not started yet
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
    Test.assertEqual(Tss.score(300, 3600000, 300), 100);   // 1 h, NP = FTP = 300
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
