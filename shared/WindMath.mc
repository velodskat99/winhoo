import Toybox.Lang;
import Toybox.Math;

//! Pure wind/heading maths. Angles in degrees, 0 = north, clockwise.
//! Wind direction follows the meteorological convention: the direction the wind comes FROM.
module WindMath {
    enum {
        KIND_CALM = 0,
        KIND_HEAD = 1,
        KIND_TAIL = 2,
        KIND_CROSS = 3
    }

    const CALM_KMH = 1.0;
    //! cos(~68 deg): beyond this share of the speed along the travel axis it counts as head/tail wind.
    const KIND_THRESHOLD = 0.38;

    function normDeg(deg as Numeric) as Float {
        var d = deg.toFloat();
        return d - 360.0 * Math.floor(d / 360.0);
    }

    //! 0 = wind straight on the nose, 90 = from the right, 180 = from behind.
    function relativeAngle(windFromDeg as Numeric, headingDeg as Numeric) as Float {
        return normDeg(windFromDeg.toFloat() - headingDeg.toFloat());
    }

    //! Positive = headwind, negative = tailwind.
    function headComponent(speed as Float, relDeg as Float) as Float {
        return (speed * Math.cos(Math.toRadians(relDeg))).toFloat();
    }

    //! Positive = from the right, negative = from the left.
    function crossComponent(speed as Float, relDeg as Float) as Float {
        return (speed * Math.sin(Math.toRadians(relDeg))).toFloat();
    }

    function classify(speed as Float, head as Float) as Number {
        if (speed < CALM_KMH) {
            return KIND_CALM;
        }
        if (head >= KIND_THRESHOLD * speed) {
            return KIND_HEAD;
        }
        if (head <= -KIND_THRESHOLD * speed) {
            return KIND_TAIL;
        }
        return KIND_CROSS;
    }

    //! Screen-space direction the streaks move in, for a heading-up display (+y is down).
    function streakVector(relDeg as Float) as Array<Float> {
        var r = Math.toRadians(relDeg);
        return [(-Math.sin(r)).toFloat(), Math.cos(r).toFloat()];
    }
}
