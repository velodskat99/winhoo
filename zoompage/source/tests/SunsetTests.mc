import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;
import Toybox.Time;

//! The live sunset path with a real Position.Location, and the stored-location parse.

(:test)
function sunsetAtRealLocation(logger as Logger) as Boolean {
    var loc = new Position.Location({:latitude => 25.03d, :longitude => 121.56d, :format => :degrees});
    var r = Sunset.at(loc, Time.now());
    if (r != null) {
        Test.assert(r[0] >= 0 && r[0] <= 23);
        Test.assert(r[1] >= 0 && r[1] <= 59);
    }
    Test.assert(Sunset.at(null, Time.now()) == null);
    return true;
}

(:test)
function storedLocationRoundTrip(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("loc");
    Application.Storage.setValue("loc", [25.03, 121.56] as Array<Float>);
    var ok = Sunset.storedLocation() != null;
    Application.Storage.setValue("loc", "nope");
    var bad = Sunset.storedLocation();
    Application.Storage.setValue("loc", [25.03] as Array<Float>);
    var short = Sunset.storedLocation();
    if (saved == null) {
        Application.Storage.deleteValue("loc");
    } else {
        Application.Storage.setValue("loc", saved);
    }
    Test.assert(ok);
    Test.assert(bad == null);
    Test.assert(short == null);
    return true;
}
