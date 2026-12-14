import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Weather;

//! Foreground wind bookkeeping shared by both data fields: smooths the heading, saves the rounded
//! position for the background service, polls Garmin weather as a fallback, and picks the reading to show.
class WindTracker {
    private const MIN_SPEED_MPS = 1.39;
    private const HEADING_ALPHA = 0.3;
    private const LOC_SAVE_SECONDS = 60;
    private const GARMIN_POLL_SECONDS = 60;

    private var _heading as HeadingFilter;
    private var _lastLocSave as Number = 0;
    private var _lastGarminPoll as Number = 0;
    private var _garmin as WindReading or Null = null;

    function initialize() {
        _heading = new HeadingFilter(HEADING_ALPHA, MIN_SPEED_MPS);
    }

    //! Call from compute(), about once per second.
    function update(info as Activity.Info) as Void {
        var heading = info.track;
        if (heading == null) {
            heading = info.currentHeading;
        }
        _heading.update(heading, info.currentSpeed);

        var now = Time.now().value();
        var loc = info.currentLocation;
        if (loc != null && now - _lastLocSave >= LOC_SAVE_SECONDS) {
            var deg = loc.toDegrees();
            // Only a ~1 km rounded position ever leaves the device.
            Application.Storage.setValue("loc", [round2(deg[0]), round2(deg[1])]);
            _lastLocSave = now;
        }
        if (now - _lastGarminPoll >= GARMIN_POLL_SECONDS) {
            _lastGarminPoll = now;
            if (Toybox has :Weather) {
                _garmin = WindState.fromGarmin(Weather.getCurrentConditions());
            }
        }
    }

    function headingDeg() as Float or Null {
        return _heading.headingDeg();
    }

    //! windData: the app's last background payload (WindSync.load / accept).
    function reading(windData, nowSec as Number) as WindReading or Null {
        return WindState.pick(WindState.parsePayload(windData), _garmin, nowSec);
    }

    private function round2(value as Numeric) as Float {
        return (Math.round(value * 100.0) / 100.0).toFloat();
    }
}
