import Toybox.Lang;

//! Drops a tap that comes less than 0.5 s after the previous one (for example a double tap),
//! so one gesture never moves two levels.
class TapFilter {
    private const MIN_GAP_MS = 500;
    private var _last as Number or Null = null;

    function initialize() {
    }

    function accept(nowMs as Number) as Boolean {
        var last = _last;
        _last = nowMs;
        return last == null || nowMs - last >= MIN_GAP_MS;
    }
}
