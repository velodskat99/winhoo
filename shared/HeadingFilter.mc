import Toybox.Lang;
import Toybox.Math;

//! Smooths the GPS track with an exponential filter on unit vectors (no 0/360 jump)
//! and freezes it while the rider is stopped, so the display does not spin at traffic lights.
class HeadingFilter {
    private var _alpha as Float;
    private var _minSpeed as Float;
    private var _sx as Float = 0.0;
    private var _sy as Float = 0.0;
    private var _hasValue as Boolean = false;

    function initialize(alpha as Float, minSpeedMps as Float) {
        _alpha = alpha;
        _minSpeed = minSpeedMps;
    }

    //! headingRad: radians, 0 = north, clockwise. speedMps: metres per second.
    function update(headingRad as Float or Null, speedMps as Float or Null) as Void {
        if (headingRad == null || speedMps == null || speedMps < _minSpeed) {
            return;
        }
        var c = Math.cos(headingRad).toFloat();
        var s = Math.sin(headingRad).toFloat();
        if (!_hasValue) {
            _sx = c;
            _sy = s;
            _hasValue = true;
            return;
        }
        _sx = (1.0 - _alpha) * _sx + _alpha * c;
        _sy = (1.0 - _alpha) * _sy + _alpha * s;
    }

    function headingDeg() as Float or Null {
        if (!_hasValue) {
            return null;
        }
        return WindMath.normDeg(Math.toDegrees(Math.atan2(_sy, _sx)));
    }
}
