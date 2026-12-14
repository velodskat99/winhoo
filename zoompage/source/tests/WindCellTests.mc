import Toybox.Lang;
import Toybox.Test;

//! The wind cell's four states: no reading, speed only, north-up (no heading yet) and relative.
(:test)
function windCellModes(logger as Logger) as Boolean {
    var withDir = new WindReading("om", 0, 270, 15.0, null, "Open-Meteo", false);
    var noDir = new WindReading("garmin", 0, null, 15.0, null, "Garmin", false);
    Test.assertEqual(WindCellMode.of(null, null), WindCellMode.NONE);
    Test.assertEqual(WindCellMode.of(null, 90.0), WindCellMode.NONE);
    Test.assertEqual(WindCellMode.of(noDir, null), WindCellMode.SPEED);
    Test.assertEqual(WindCellMode.of(noDir, 90.0), WindCellMode.SPEED);
    Test.assertEqual(WindCellMode.of(withDir, null), WindCellMode.NORTH);
    Test.assertEqual(WindCellMode.of(withDir, 90.0), WindCellMode.RELATIVE);
    return true;
}
