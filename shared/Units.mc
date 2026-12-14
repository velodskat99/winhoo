import Toybox.Lang;
import Toybox.System;

module Units {
    enum {
        UNIT_AUTO = 0,
        UNIT_KMH = 1,
        UNIT_MPH = 2,
        UNIT_MS = 3,
        UNIT_KN = 4
    }

    function resolve(setting as Number) as Number {
        if (setting != UNIT_AUTO) {
            return setting;
        }
        return System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE ? UNIT_MPH : UNIT_KMH;
    }

    function convert(kmh as Float, unit as Number) as Float {
        if (unit == UNIT_MPH) {
            return kmh * 0.621371;
        }
        if (unit == UNIT_MS) {
            return kmh / 3.6;
        }
        if (unit == UNIT_KN) {
            return kmh * 0.539957;
        }
        return kmh;
    }

    function label(unit as Number) as String {
        if (unit == UNIT_MPH) {
            return "mph";
        }
        if (unit == UNIT_MS) {
            return "m/s";
        }
        if (unit == UNIT_KN) {
            return "kn";
        }
        return "km/h";
    }

    //! Rounded, non-negative integer text for display.
    function text(kmh as Float, unit as Number) as String {
        return (convert(kmh.abs(), unit) + 0.5).toNumber().toString();
    }
}
