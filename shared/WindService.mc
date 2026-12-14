import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

//! Runs every 5 minutes in the background: asks Open-Meteo for the wind at the rounded position.
//! Keep this class small; background memory is tight.
(:background)
class WindService extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var loc = Application.Storage.getValue("loc");
        if (!(loc instanceof Array) || (loc as Array).size() < 2) {
            Background.exit({ "ok" => false, "code" => -1 });
            return;
        }
        var coords = loc as Array<Float>;
        Communications.makeWebRequest(
            OpenMeteo.URL,
            OpenMeteo.params(coords[0], coords[1]),
            {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onResponse)
        );
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        var payload = code == 200 ? OpenMeteo.toPayload(data) : null;
        Background.exit(payload != null ? payload : { "ok" => false, "code" => code });
    }
}
