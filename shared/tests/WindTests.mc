import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

//! Run with: monkeyc --unit-test ... then monkeydo <prg> edge1040 -t

function approxEqual(a as Float, b as Float) as Boolean {
    return (a - b).abs() < 0.01;
}

(:test)
function relativeAngleWraps(logger as Logger) as Boolean {
    Test.assert(approxEqual(WindMath.relativeAngle(10, 350), 20.0));
    Test.assert(approxEqual(WindMath.relativeAngle(350, 10), 340.0));
    Test.assert(approxEqual(WindMath.relativeAngle(250, 250), 0.0));
    return true;
}

(:test)
function headAndCrossComponents(logger as Logger) as Boolean {
    Test.assert(approxEqual(WindMath.headComponent(20.0, 0.0), 20.0));
    Test.assert(approxEqual(WindMath.headComponent(20.0, 180.0), -20.0));
    Test.assert(approxEqual(WindMath.crossComponent(20.0, 90.0), 20.0));
    Test.assert(approxEqual(WindMath.crossComponent(20.0, 270.0), -20.0));
    return true;
}

(:test)
function classifiesWindKinds(logger as Logger) as Boolean {
    Test.assertEqual(WindMath.classify(0.5, 0.5), WindMath.KIND_CALM);
    Test.assertEqual(WindMath.classify(20.0, 15.0), WindMath.KIND_HEAD);
    Test.assertEqual(WindMath.classify(20.0, -15.0), WindMath.KIND_TAIL);
    Test.assertEqual(WindMath.classify(20.0, 2.0), WindMath.KIND_CROSS);
    return true;
}

(:test)
function streaksMoveTowardRiderInHeadwind(logger as Logger) as Boolean {
    var v = WindMath.streakVector(0.0);
    Test.assert(approxEqual(v[0], 0.0));
    Test.assert(approxEqual(v[1], 1.0));
    v = WindMath.streakVector(90.0);
    Test.assert(approxEqual(v[0], -1.0));
    return true;
}

(:test)
function freezesBelowMinSpeed(logger as Logger) as Boolean {
    var filter = new HeadingFilter(0.3, 1.39);
    filter.update(Math.toRadians(90.0).toFloat(), 5.0);
    var before = filter.headingDeg() as Float;
    filter.update(Math.toRadians(270.0).toFloat(), 0.5);
    Test.assert(approxEqual(filter.headingDeg() as Float, before));
    return true;
}

(:test)
function smoothsAcrossNorth(logger as Logger) as Boolean {
    var filter = new HeadingFilter(0.5, 1.39);
    filter.update(Math.toRadians(350.0).toFloat(), 5.0);
    filter.update(Math.toRadians(10.0).toFloat(), 5.0);
    var h = filter.headingDeg() as Float;
    Test.assert(h > 355.0 || h < 5.0);
    return true;
}

(:test)
function buildsOpenMeteoQuery(logger as Logger) as Boolean {
    var params = OpenMeteo.params(24.8049, 120.9711);
    Test.assertEqual(params["latitude"], "24.80");
    Test.assertEqual(params["longitude"], "120.97");
    Test.assertEqual(params["current"], "wind_speed_10m,wind_direction_10m,wind_gusts_10m");
    Test.assertEqual(params["wind_speed_unit"], "kmh");
    Test.assertEqual(params["timeformat"], "unixtime");
    return true;
}

(:test)
function parsesOpenMeteoCurrent(logger as Logger) as Boolean {
    var payload = OpenMeteo.toPayload({
        "latitude" => 24.8, "longitude" => 120.98,
        "current" => { "time" => 1796187600, "interval" => 900, "wind_speed_10m" => 7.7, "wind_direction_10m" => 273, "wind_gusts_10m" => 20.5 }
    }) as Dictionary;
    Test.assertEqual(payload["ok"], true);
    Test.assertEqual(payload["src"], "openmeteo");
    Test.assertEqual(payload["attr"], "Open-Meteo");
    var reading = WindState.parsePayload(payload) as WindReading;
    Test.assertEqual(reading.t, 1796187600);
    Test.assertEqual(reading.dir, 273);
    Test.assert(approxEqual(reading.spdKmh, 7.7));
    Test.assert(approxEqual(reading.gstKmh as Float, 20.5));
    return true;
}

(:test)
function rejectsOpenMeteoWithoutWind(logger as Logger) as Boolean {
    Test.assert(OpenMeteo.toPayload(null) == null);
    Test.assert(OpenMeteo.toPayload({ "error" => true, "reason" => "Parameter error" }) == null);
    Test.assert(OpenMeteo.toPayload({ "current" => { "time" => 1796187600 } }) == null);
    return true;
}

(:test)
function marksStaleAfter30Min(logger as Logger) as Boolean {
    var reading = WindState.parsePayload({
        "ok" => true, "src" => "apple", "t" => 1000, "dir" => 250, "spd" => 15.0, "gst" => 24.0, "attr" => "Apple Weather"
    }) as WindReading;
    Test.assert(!WindState.isStale(reading, 1000 + 1799));
    Test.assert(WindState.isStale(reading, 1000 + 1801));
    Test.assert(WindState.pick(reading, null, 1000 + 5401) == null);
    return true;
}

(:test)
function toleratesMissingFields(logger as Logger) as Boolean {
    var reading = WindState.parsePayload({ "ok" => true, "src" => "openmeteo", "t" => 1000, "spd" => 0, "attr" => "x" }) as WindReading;
    Test.assert(reading.dir == null);
    Test.assert(reading.gstKmh == null);
    Test.assertEqual(WindMath.classify(reading.spdKmh, 0.0), WindMath.KIND_CALM);
    Test.assert(WindState.parsePayload({ "ok" => false }) == null);
    Test.assert(WindState.parsePayload(null) == null);
    return true;
}
