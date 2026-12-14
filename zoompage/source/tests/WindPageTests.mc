import Toybox.Lang;
import Toybox.Test;

//! Wind page layout rules (same thresholds as the Wind Streaks field).

(:test)
function windPageLayoutThresholds(logger as Logger) as Boolean {
    Test.assertEqual(WindPageLayout.layoutFor(282, 462), WindPageLayout.FULL);
    Test.assertEqual(WindPageLayout.layoutFor(480, 300), WindPageLayout.FULL);
    Test.assertEqual(WindPageLayout.layoutFor(282, 228), WindPageLayout.HALF);
    Test.assertEqual(WindPageLayout.layoutFor(140, 150), WindPageLayout.HALF);
    Test.assertEqual(WindPageLayout.layoutFor(130, 228), WindPageLayout.SMALL);
    Test.assertEqual(WindPageLayout.layoutFor(282, 140), WindPageLayout.SMALL);
    return true;
}

//! Cap height of the big number: a fifth of the page when full, 30 % when half.
(:test)
function windPageNumberCap(logger as Logger) as Boolean {
    Test.assertEqual(WindPageLayout.numberCap(462, true), 92);
    Test.assertEqual(WindPageLayout.numberCap(228, false), 68);
    return true;
}

//! The rider arrow grows with the page width (Edge 1040 width = 1.0).
(:test)
function windPageRiderScale(logger as Logger) as Boolean {
    Test.assert(WindPageLayout.riderScale(282, true) == 1.0);
    Test.assert(WindPageLayout.riderScale(480, true) > 1.6);
    Test.assert(WindPageLayout.riderScale(282, false) == 0.7);
    return true;
}
