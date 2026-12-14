import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The background process loads this class too, so it is annotated (:background).
//! getInitialView / onSettingsChanged only ever run in the foreground.
(:background)
class WindFieldApp extends Application.AppBase {
    //! Last good payload from the background service (see OpenMeteo.toPayload).
    var windData as Dictionary or Null = null;
    private var _view = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        windData = WindSync.load();
        WindSync.register();
        var view = new WindFieldView();
        _view = view;
        return [view];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new WindService()];
    }

    function onBackgroundData(data as Application.PersistableType) as Void {
        var accepted = WindSync.accept(data);
        if (accepted != null) {
            windData = accepted;
            WatchUi.requestUpdate();
        }
    }

    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as WindFieldView).loadSettings();
        }
        WatchUi.requestUpdate();
    }
}
