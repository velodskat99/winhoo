import Toybox.Lang;
import Toybox.Weather;

class WindReading {
    var src as String;
    var t as Number;
    var dir as Number or Null;
    var spdKmh as Float;
    var gstKmh as Float or Null;
    var attr as String;
    var stale as Boolean;

    function initialize(src as String, t as Number, dir as Number or Null, spdKmh as Float,
                        gstKmh as Float or Null, attr as String, stale as Boolean) {
        self.src = src;
        self.t = t;
        self.dir = dir;
        self.spdKmh = spdKmh;
        self.gstKmh = gstKmh;
        self.attr = attr;
        self.stale = stale;
    }
}

//! Chooses the wind reading to show: Open-Meteo (via the background service) first, Garmin's built-in weather as fallback.
module WindState {
    const STALE_SECONDS = 1800;
    const MAX_AGE_SECONDS = 5400;

    //! `data` is the dictionary the background service passes to onBackgroundData (ok, src, t, dir, spd, gst, attr).
    function parsePayload(data) as WindReading or Null {
        if (!(data instanceof Dictionary)) {
            return null;
        }
        var d = data as Dictionary;
        if (d["ok"] != true || d["spd"] == null || d["t"] == null) {
            return null;
        }
        var dir = d["dir"];
        var gst = d["gst"];
        var src = d["src"];
        var attr = d["attr"];
        return new WindReading(
            src instanceof String ? src as String : "?",
            (d["t"] as Numeric).toNumber(),
            dir == null ? null : (dir as Numeric).toNumber(),
            (d["spd"] as Numeric).toFloat(),
            gst == null ? null : (gst as Numeric).toFloat(),
            attr instanceof String ? attr as String : "",
            d["stale"] == true
        );
    }

    function fromGarmin(cc as Weather.CurrentConditions or Null) as WindReading or Null {
        if (cc == null) {
            return null;
        }
        var speed = cc.windSpeed;
        var observed = cc.observationTime;
        if (speed == null || observed == null) {
            return null;
        }
        return new WindReading("garmin", observed.value(), cc.windBearing, (speed * 3.6).toFloat(), null, "Garmin", false);
    }

    function pick(backend as WindReading or Null, garmin as WindReading or Null, nowSec as Number) as WindReading or Null {
        if (backend != null && nowSec - backend.t <= MAX_AGE_SECONDS) {
            return backend;
        }
        if (garmin != null && nowSec - garmin.t <= MAX_AGE_SECONDS) {
            return garmin;
        }
        return null;
    }

    function isStale(r as WindReading, nowSec as Number) as Boolean {
        return r.stale || nowSec - r.t > STALE_SECONDS;
    }
}
