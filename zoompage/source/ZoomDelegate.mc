import Toybox.Lang;
import Toybox.WatchUi;

//! DataField has no onTap of its own; touch input reaches a data field through this delegate.
class ZoomDelegate extends WatchUi.InputDelegate {
    private var _view as ZoomPageView;

    function initialize(view as ZoomPageView) {
        InputDelegate.initialize();
        _view = view;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        return _view.onTapAt(clickEvent.getCoordinates());
    }
}
