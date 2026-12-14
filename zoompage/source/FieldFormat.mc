import Toybox.Lang;

//! Field codes (the order of the settings lists) and pure text formatting for the cells.
module FieldFormat {
    enum {
        F_SPEED = 0,
        F_AVG_SPEED = 1,
        F_POWER3S = 2,
        F_AVG_POWER = 3,
        F_HR = 4,
        F_AVG_HR = 5,
        F_CADENCE = 6,
        F_DISTANCE = 7,
        F_TIMER = 8,
        F_ASCENT = 9,
        F_GRADE = 10,
        F_ALTITUDE = 11,
        F_CLOCK = 12,
        F_WIND = 13,
        F_NONE = 14,
        F_LAP_TIME = 15,
        F_LAP_POWER = 16,
        F_LAP_HR = 17,
        F_NP = 18,
        F_WKG = 19,
        F_SUNSET = 20,
        F_BATTERY = 21,
        F_GEAR = 22,
        F_WORK = 23,
        F_TSS = 24,
        F_DI2 = 25,
        F_COUNT = 26
    }

    const DEFAULT_FIELDS = [F_POWER3S, F_LAP_POWER, F_LAP_TIME, F_HR, F_CADENCE, F_GEAR, F_SPEED, F_WIND, F_DISTANCE] as Array<Number>;
    const DEFAULT_FIELDS_P2 = [F_TIMER, F_DISTANCE, F_ASCENT, F_NP, F_TSS, F_WORK, F_DI2, F_WIND, F_CLOCK] as Array<Number>;
    //! Menu order by category: live, average, lap, training, time and distance, other, blank.
    const FIELD_ORDER = [F_SPEED, F_POWER3S, F_HR, F_CADENCE, F_GRADE, F_GEAR, F_WIND, F_AVG_SPEED, F_AVG_POWER, F_AVG_HR, F_LAP_TIME, F_LAP_POWER, F_LAP_HR, F_NP, F_WKG, F_WORK, F_TSS, F_TIMER, F_DISTANCE, F_CLOCK, F_SUNSET, F_ASCENT, F_ALTITUDE, F_BATTERY, F_DI2, F_NONE] as Array<Number>;
    const NO_DATA = "n/a";
    //! TIME and LAP T. before the activity timer has started.
    const NOT_STARTED = "--:--";
    const MPS_TO_KMH = 3.6;
    const MPS_TO_MPH = 2.236936;
    const M_TO_FT = 3.28084;

    function speed(mps as Numeric or Null, metric as Boolean) as String {
        if (mps == null) {
            return NO_DATA;
        }
        return (mps * (metric ? MPS_TO_KMH : MPS_TO_MPH)).format("%.1f");
    }

    function distance(m as Numeric or Null, metric as Boolean) as String {
        if (m == null) {
            return NO_DATA;
        }
        return (m / (metric ? 1000.0 : 1609.344)).format("%.1f");
    }

    function elevation(m as Numeric or Null, metric as Boolean) as String {
        if (m == null) {
            return NO_DATA;
        }
        return integer(metric ? m : m * M_TO_FT);
    }

    //! Nearest whole number (halves away from zero).
    function integer(v as Numeric or Null) as String {
        if (v == null) {
            return NO_DATA;
        }
        var f = v.toFloat();
        var n = f >= 0 ? (f + 0.5).toNumber() : -((-f + 0.5).toNumber());
        return n.toString();
    }

    //! m:ss, or h:mm:ss from one hour.
    function timer(ms as Number or Null) as String {
        if (ms == null) {
            return NO_DATA;
        }
        var s = ms / 1000;
        var h = s / 3600;
        var m = (s % 3600) / 60;
        var sec = (s % 60).format("%02d");
        if (h > 0) {
            return h.toString() + ":" + m.format("%02d") + ":" + sec;
        }
        return m.toString() + ":" + sec;
    }

    //! A timer value for TIME and LAP T.: NOT_STARTED while the activity timer (activityMs) is null
    //! or 0, otherwise timer(ms).
    function timerText(ms as Number or Null, activityMs as Number or Null) as String {
        if (activityMs == null || activityMs == 0) {
            return NOT_STARTED;
        }
        return timer(ms);
    }

    function clock(hour as Number, min as Number, is24 as Boolean) as String {
        var hh = hour;
        if (!is24) {
            hh = hour % 12;
            if (hh == 0) {
                hh = 12;
            }
        }
        return hh.toString() + ":" + min.format("%02d");
    }

    //! Widest text a field normally shows. One font is picked per cell from this, so digits do not jump in size.
    function template(code as Number) as String {
        if (code == F_SPEED || code == F_AVG_SPEED) {
            return "88.8";
        }
        if (code == F_DISTANCE) {
            return "888.8";
        }
        if (code == F_TIMER) {
            return "8:88:88";
        }
        if (code == F_CLOCK || code == F_LAP_TIME || code == F_SUNSET) {
            return "88:88";
        }
        if (code == F_WKG) {
            return "8.8";
        }
        if (code == F_GEAR) {
            return "88/88";
        }
        if (code == F_ASCENT || code == F_ALTITUDE || code == F_WORK) {
            return "8888";
        }
        if (code == F_GRADE) {
            return "-18";
        }
        if (code == F_POWER3S || code == F_AVG_POWER || code == F_LAP_POWER || code == F_NP || code == F_BATTERY || code == F_TSS
            || code == F_DI2) {
            return "888";
        }
        return "188";
    }

    //! Prefer descriptive titles. Fields already named in full keep their unit-aware label.
    function labelLong(code as Number, metricDist as Boolean, metricElev as Boolean, windUnit as Number) as String {
        switch (code) {
            case F_SPEED: return metricDist ? "KPH" : "MPH";
            case F_AVG_SPEED: return metricDist ? "AVG SPEED KPH" : "AVG SPEED MPH";
            case F_POWER3S: return "POWER 3S";
            case F_AVG_POWER: return "AVG POWER";
            case F_HR: return "HEART RATE";
            case F_AVG_HR: return "AVG HR BPM";
            case F_CADENCE: return "CADENCE";
            case F_DISTANCE: return metricDist ? "DISTANCE KM" : "DISTANCE MI";
            case F_TIMER: return "RIDE TIME";
            case F_CLOCK: return "TIME";
            case F_ASCENT: return metricElev ? "ASCENT M" : "ASCENT FT";
            case F_ALTITUDE: return metricElev ? "ALTITUDE M" : "ALTITUDE FT";
            case F_LAP_TIME: return "LAP TIME";
            case F_LAP_POWER: return "LAP POWER";
            case F_LAP_HR: return "LAP HR BPM";
            case F_NP: return "NP W";
            case F_WKG: return "3S W/KG";
            case F_BATTERY: return "BATTERY %";
            case F_WORK: return "WORK KJ";
            case F_TSS: return "RIDE TSS";
            case F_DI2: return "DI2 BATT %";
        }
        return label(code, metricDist, metricElev, windUnit);
    }

    //! Cell label for a field ("" for none). Wind shows the resolved wind unit (Units.UNIT_*).
    function label(code as Number, metricDist as Boolean, metricElev as Boolean, windUnit as Number) as String {
        switch (code) {
            case F_SPEED: return metricDist ? "KPH" : "MPH";
            case F_AVG_SPEED: return metricDist ? "AVG KPH" : "AVG MPH";
            case F_POWER3S: return "W 3S";
            case F_AVG_POWER: return "AVG W";
            case F_HR: return "BPM";
            case F_AVG_HR: return "AVG BPM";
            case F_CADENCE: return "RPM";
            case F_DISTANCE: return metricDist ? "KM" : "MI";
            case F_TIMER: return "RIDE T.";
            case F_ASCENT: return metricElev ? "ASC M" : "ASC FT";
            case F_GRADE: return "GRADE %";
            case F_ALTITUDE: return metricElev ? "ALT M" : "ALT FT";
            case F_CLOCK: return "TIME";
            case F_WIND:
                if (windUnit == Units.UNIT_MPH) { return "WIND MPH"; }
                if (windUnit == Units.UNIT_MS) { return "WIND M/S"; }
                if (windUnit == Units.UNIT_KN) { return "WIND KT"; }
                return "WIND KPH";
            case F_LAP_TIME: return "LAP T.";
            case F_LAP_POWER: return "LAP W";
            case F_LAP_HR: return "LAP BPM";
            case F_NP: return "NP";
            case F_WKG: return "W/KG";
            case F_SUNSET: return "SUNSET";
            case F_BATTERY: return "BATT %";
            case F_GEAR: return "GEAR";
            case F_WORK: return "KJ";
            case F_TSS: return "TSS";
            case F_DI2: return "DI2 %";
        }
        return "";
    }

    //! Watts per kilogram, one decimal. Weight is in grams (UserProfile.weight).
    function wkg(watts as Number or Null, weightG as Number or Null) as String {
        if (watts == null || weightG == null || weightG <= 0) {
            return NO_DATA;
        }
        return (watts.toFloat() / (weightG / 1000.0)).format("%.1f");
    }

    //! Gear as teeth ("52/13", or "13" with one chainring) when the sizes are known, else as indexes ("2-7", "7").
    //! A value of 0 or less counts as missing.
    function gear(fSize as Number or Null, rSize as Number or Null, fIdx as Number or Null, rIdx as Number or Null, fMax as Number or Null) as String {
        // One chainring: reported as such, or no front derailleur data at all.
        var single = (fMax != null && fMax == 1) || !(positive(fSize) || positive(fIdx));
        if (positive(rSize) && (single || positive(fSize))) {
            return single ? rSize.toString() : fSize.toString() + "/" + rSize.toString();
        }
        if (positive(rIdx) && (single || positive(fIdx))) {
            return single ? rIdx.toString() : fIdx.toString() + "-" + rIdx.toString();
        }
        return NO_DATA;
    }

    function positive(v as Number or Null) as Boolean {
        return v != null && v > 0;
    }

    //! Battery percent, rounded and kept within 0..100.
    function battery(pct as Float or Null) as String {
        if (pct == null) {
            return NO_DATA;
        }
        return integer(pct < 0.0 ? 0.0 : (pct > 100.0 ? 100.0 : pct));
    }
}
