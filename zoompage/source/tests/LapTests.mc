import Toybox.Lang;
import Toybox.Test;

//! Lap statistics and normalized power.

(:test)
function lapAveragesCountZerosSkipNulls(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, 200, 150);
    s.sample(1000, true, 0, null);
    s.sample(2000, true, null, 160);
    s.sample(3000, true, 100, null);
    Test.assertEqual(s.avgPower(), 100);
    Test.assertEqual(s.avgHr(), 155);
    return true;
}

(:test)
function lapIgnoresStoppedTimer(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, 300, 140);
    s.sample(1000, false, 0, 90);
    Test.assertEqual(s.avgPower(), 300);
    Test.assertEqual(s.avgHr(), 140);
    Test.assertEqual(s.timeMs(1000), 1000);
    return true;
}

(:test)
function lapStartsNewLap(logger as Logger) as Boolean {
    var s = new LapStats();
    for (var t = 0; t < 10; t++) { s.sample(t * 1000, true, 300, null); }
    s.lap(10000);
    s.sample(10000, true, 100, null);
    s.sample(11000, true, 100, null);
    Test.assertEqual(s.avgPower(), 100);
    Test.assertEqual(s.timeMs(25000), 15000);
    return true;
}

(:test)
function lapPowerNullWithoutReadings(logger as Logger) as Boolean {
    var s = new LapStats();
    s.sample(0, true, null, null);
    s.sample(1000, true, null, null);
    Test.assert(s.avgPower() == null);
    Test.assert(s.avgHr() == null);
    return true;
}

//! Review focus 3.
(:test)
function lapWhileStoppedOrBeforeFirstSample(logger as Logger) as Boolean {
    var s = new LapStats();
    s.lap(null);
    s.sample(5000, true, 100, null);
    Test.assertEqual(s.timeMs(8000), 3000);
    s.sample(9000, false, null, null);
    s.lap(9000);
    Test.assertEqual(s.timeMs(9000), 0);
    Test.assert(s.avgPower() == null);
    return true;
}

//! Review focus 2.
(:test)
function resetClearsLapAndNp(logger as Logger) as Boolean {
    var s = new LapStats();
    var np = new NpCalc();
    for (var t = 0; t < 40; t++) { s.sample(t * 1000, true, 250, 150); np.sample(true, 250); }
    s.reset();
    np.reset();
    Test.assert(s.timeMs(0) == null);
    Test.assert(s.avgPower() == null);
    Test.assert(np.value() == null);
    s.sample(0, false, null, null);
    Test.assertEqual(s.timeMs(0), 0);
    return true;
}

(:test)
function npOfSteadyPowerIsThatPower(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 60; i++) { np.sample(true, 200); }
    Test.assertEqual(np.value(), 200);
    return true;
}

(:test)
function npNeeds30Samples(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 29; i++) { np.sample(true, 200); }
    np.sample(true, null);
    np.sample(false, 200);
    Test.assert(np.value() == null);
    np.sample(true, 200);
    Test.assertEqual(np.value(), 200);
    return true;
}

(:test)
function npWeighsSurges(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 30; i++) { np.sample(true, 100); }
    for (var j = 0; j < 30; j++) { np.sample(true, 300); }
    var v = np.value() as Number;
    Test.assert(v > 200 && v < 300);
    return true;
}

//! Review focus 1.
(:test)
function npNoOverflowAtHighPower(logger as Logger) as Boolean {
    var np = new NpCalc();
    for (var i = 0; i < 600; i++) { np.sample(true, 2000); }
    Test.assertEqual(np.value(), 2000);
    return true;
}

(:test)
function timerWatchDetectsBackwardsOnly(logger as Logger) as Boolean {
    var w = new TimerWatch();
    Test.assert(!w.wentBackwards(null));
    Test.assert(!w.wentBackwards(5000));
    Test.assert(!w.wentBackwards(5000));
    Test.assert(!w.wentBackwards(null));
    Test.assert(!w.wentBackwards(6000));
    Test.assert(w.wentBackwards(100));
    // The lower value is the new reference.
    Test.assert(!w.wentBackwards(200));
    return true;
}
