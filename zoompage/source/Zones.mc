import Toybox.Lang;
import Toybox.Math;

//! Top-bar zone maths (pure). Zone 0 means no data, and the bar is hidden.
module Zones {
    //! Zones 1..5: grey, deep blue, bright green, amber, deep red.
    const COLORS = [0xAAAAAA, 0x378ADD, 0x4CD964, 0xFFB000, 0xB00020] as Array<Number>;
    const FASTER = 0x1D9E75;
    const SLOWER = 0xEF9F27;

    //! zones: Garmin's [zone 1 min, zone 1 max, zone 2 max, zone 3 max, zone 4 max, zone 5 max].
    function hrZone(hr as Number or Null, zones as Array<Number> or Null) as Number {
        if (hr == null || zones == null || zones.size() < 6) {
            return 0;
        }
        for (var i = 1; i <= 5; i++) {
            if (hr <= zones[i]) {
                return i;
            }
        }
        return 5;
    }

    //! Five zones from FTP: <55 %, 55-75, 75-90, 90-105, >105. FTP 0 means not set.
    function powerZone(watts as Number or Null, ftp as Number) as Number {
        if (watts == null || ftp <= 0) {
            return 0;
        }
        var r = watts.toFloat() / ftp;
        if (r < 0.55) {
            return 1;
        }
        if (r < 0.75) {
            return 2;
        }
        if (r < 0.90) {
            return 3;
        }
        if (r < 1.05) {
            return 4;
        }
        return 5;
    }

    //! 1 at or above the average, -1 below it, 0 without data.
    function speedTrend(speed as Float or Null, avg as Float or Null) as Number {
        if (speed == null || avg == null) {
            return 0;
        }
        return speed >= avg ? 1 : -1;
    }

    //! Zone that colours a whole cell (Wahoo-style): the current heart-rate cell by heart-rate zone and
    //! the 3 s power cell by power zone; 0 for every other field or without data.
    function fieldZone(code as Number, hr as Number or Null, zones as Array<Number> or Null,
                       watts as Number or Null, ftp as Number) as Number {
        if (code == FieldFormat.F_HR) {
            return hrZone(hr, zones);
        }
        if (code == FieldFormat.F_POWER3S) {
            return powerZone(watts, ftp);
        }
        return 0;
    }

    //! WCAG relative luminance uses linear sRGB channels.
    function linearChannel(channel as Number) as Float {
        var c = channel / 255.0;
        if (c <= 0.04045) {
            return c / 12.92;
        }
        return Math.pow((c + 0.055) / 1.055, 2.4).toFloat();
    }

    function luminance(color as Number) as Float {
        return 0.2126 * linearChannel((color >> 16) & 0xFF)
             + 0.7152 * linearChannel((color >> 8) & 0xFF)
             + 0.0722 * linearChannel(color & 0xFF);
    }

    function contrast(a as Number, b as Number) as Float {
        var x = luminance(a) + 0.05;
        var y = luminance(b) + 0.05;
        return x >= y ? x / y : y / x;
    }

    //! Compare black (x / 0.05) with white (1.05 / x) using one luminance calculation.
    function textOn(color as Number) as Number {
        var x = luminance(color) + 0.05;
        return x * x >= 1.05 * 0.05 ? 0x000000 : 0xFFFFFF;
    }

    //! Text colour on a zone cell: white on Z2 (Kevin chose the original blue 0x378ADD with white text,
    //! 2026-12-13), otherwise the higher-contrast black or white. textOn() itself is unchanged.
    function zoneText(zone as Number) as Number {
        var c = zoneColor(zone);
        if (c == null) {
            return 0x000000;
        }
        return zone == 2 ? 0xFFFFFF : textOn(c);
    }

    //! Fill for the Di2 battery cell at 25 % or less: light red (0xE24B4A at 35 % over white), or dark
    //! red (the same over black) on a dark background. Null above 25 % and without a reading.
    function di2Fill(pct as Number or Null, bg as Number) as Number or Null {
        if (pct == null || pct > 25) {
            return null;
        }
        return textOn(bg) == 0xFFFFFF ? 0x4F1A1A : 0xF5C0C0;
    }

    function zoneColor(zone as Number) as Number or Null {
        return zone >= 1 && zone <= 5 ? COLORS[zone - 1] : null;
    }

    function trendColor(trend as Number) as Number or Null {
        if (trend > 0) {
            return FASTER;
        }
        if (trend < 0) {
            return SLOWER;
        }
        return null;
    }
}
