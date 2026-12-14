import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Time;

//! Background-fetch bookkeeping shared by both data fields. Each app has its own Storage,
//! so the "wind" payloads never mix.
module WindSync {
    const FETCH_INTERVAL_SECONDS = 300;

    function register() as Void {
        if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(FETCH_INTERVAL_SECONDS));
        }
    }

    function unregister() as Void {
        Background.deleteTemporalEvent();
    }

    //! Last good payload stored by accept(), or null.
    function load() as Dictionary or Null {
        var stored = Application.Storage.getValue("wind");
        return stored instanceof Dictionary ? stored as Dictionary : null;
    }

    //! Stores a good payload from the background service and returns it; null for failures.
    function accept(data) as Dictionary or Null {
        if (data instanceof Dictionary && (data as Dictionary)["ok"] == true) {
            Application.Storage.setValue("wind", data as Dictionary);
            return data as Dictionary;
        }
        return null;
    }
}
