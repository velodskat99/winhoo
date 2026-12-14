import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

//! Today's sunset time at a location, from the device's weather service.
module Sunset {
    //! Local sunset as [hour, min], or null without a location, without Weather.getSunset
    //! (API 3.3.0) or when the device has no sunset for the place.
    function at(loc as Position.Location or Null, now as Time.Moment) as [Number, Number] or Null {
        if (loc == null || !(Toybox has :Weather && Weather has :getSunset)) {
            return null;
        }
        var moment = Weather.getSunset(loc, now);
        if (moment == null) {
            return null;
        }
        var t = Gregorian.info(moment, Time.FORMAT_SHORT);
        return [t.hour, t.min] as [Number, Number];
    }

    //! The ~1 km position saved by WindTracker ([lat, lon] in degrees), or null when none is stored.
    function storedLocation() as Position.Location or Null {
        var v = Application.Storage.getValue("loc");
        if (!(v instanceof Array) || (v as Array).size() < 2) {
            return null;
        }
        var lat = (v as Array)[0];
        var lon = (v as Array)[1];
        if (!(lat instanceof Number || lat instanceof Float || lat instanceof Double)
            || !(lon instanceof Number || lon instanceof Float || lon instanceof Double)) {
            return null;
        }
        return new Position.Location({:latitude => lat, :longitude => lon, :format => :degrees});
    }
}
