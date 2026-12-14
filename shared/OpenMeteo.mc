import Toybox.Lang;

//! Direct Open-Meteo access from the background service (free API, no key, non-commercial use).
//! Data is CC BY 4.0: the view shows "Open-Meteo" as the source.
(:background)
module OpenMeteo {
    const URL = "https://api.open-meteo.com/v1/forecast";

    //! Query for the current 10 m wind; coordinates rounded to ~1 km before they leave the device.
    function params(lat as Float, lon as Float) as Dictionary {
        return {
            "latitude" => lat.format("%.2f"),
            "longitude" => lon.format("%.2f"),
            "current" => "wind_speed_10m,wind_direction_10m,wind_gusts_10m",
            "wind_speed_unit" => "kmh",
            "timeformat" => "unixtime"
        };
    }

    //! Turns an Open-Meteo response into the small payload the view reads, or null if it has no wind.
    function toPayload(data) as Dictionary or Null {
        if (!(data instanceof Dictionary)) {
            return null;
        }
        var current = (data as Dictionary)["current"];
        if (!(current instanceof Dictionary)) {
            return null;
        }
        var c = current as Dictionary;
        if (c["wind_speed_10m"] == null || c["time"] == null) {
            return null;
        }
        return {
            "ok" => true,
            "src" => "openmeteo",
            "t" => c["time"],
            "dir" => c["wind_direction_10m"],
            "spd" => c["wind_speed_10m"],
            "gst" => c["wind_gusts_10m"],
            "attr" => "Open-Meteo"
        };
    }
}
