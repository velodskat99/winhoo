import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The background process loads this class too, so it is annotated (:background).
//! getInitialView / onSettingsChanged only ever run in the foreground.
(:background)
class ZoomPageApp extends Application.AppBase {
    //! Last good payload from the background service (see OpenMeteo.toPayload).
    var windData as Dictionary or Null = null;
    private var _view = null;
    private var _di2 = null;                    // Di2Reader, foreground only

    function initialize() {
        AppBase.initialize();
    }

    //! Data fields receive taps through the InputDelegate returned beside the view.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        windData = WindSync.load();
        var di2 = new Di2Reader();
        _di2 = di2;
        var view = new ZoomPageView(di2);
        _view = view;
        syncBackground(view);
        di2.sync(view.needsDi2());
        return [view, new ZoomDelegate(view)];
    }

    //! On-device settings, opened from the activity menu on the Edge. Phone settings only show up for
    //! apps installed from the Connect IQ store, so this is how a sideloaded copy gets set up.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        var menu = new SettingsMenu();
        return [menu, new SettingsDelegate(menu)];
    }

    //! Forget Di2, from the settings menu: through the running reader, or straight from storage when the
    //! settings were opened outside a ride.
    function forgetDi2() as Void {
        if (_di2 != null) {
            (_di2 as Di2Reader).forget();
        } else {
            Di2Build.forget();
        }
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
            var view = _view as ZoomPageView;
            view.loadSettings();
            view.applySettings();
            syncBackground(view);
            (_di2 as Di2Reader).sync(view.needsDi2());
        }
        WatchUi.requestUpdate();
    }

    //! The background process calls this too; it has no Di2 reader.
    function onStop(state as Dictionary or Null) as Void {
        if (_di2 != null) {
            (_di2 as Di2Reader).stop();
        }
    }

    //! Ask Open-Meteo only when a page shows the wind cell or the wind page.
    private function syncBackground(view as ZoomPageView) as Void {
        if (view.needsWind()) {
            WindSync.register();
        } else {
            WindSync.unregister();
        }
    }
}
