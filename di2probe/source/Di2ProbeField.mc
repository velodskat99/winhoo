import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Shows a short status, e.g. "S12 C1 B87%": S = devices seen, C = Shimano-looking devices,
//! B = battery read from the standard Battery service, NO = connected but no battery came back,
//! F = failed connection attempts, PAIR / READ = connecting / reading, END = stopped after 20 minutes.
//! After a battery value: R1 = waiting for the reconnect, R2 = reconnect read done, R2X = it gave up.
//! Details go to the log file.
//! A plain DataField that draws its own text: SimpleDataField crashes the SDK 9.3.0 simulator.
class Di2ProbeField extends WatchUi.DataField {
    private const FONTS = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
    private var _probe as Probe;
    private var _text as String = "REG";

    function initialize(probe as Probe) {
        DataField.initialize();
        _probe = probe;
    }

    //! Called about once a second; it also drives the probe's timeouts (data fields have no timers).
    function compute(info as Activity.Info) as Void {
        _probe.tick();
        _text = _probe.status();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var bg = getBackgroundColor();
        dc.setColor(bg == Graphics.COLOR_BLACK ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK, bg);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        var top = dc.getFontHeight(Graphics.FONT_XTINY);
        dc.drawText(w / 2, 0, Graphics.FONT_XTINY, "DI2 PROBE", Graphics.TEXT_JUSTIFY_CENTER);
        var font = Graphics.FONT_XTINY;
        for (var i = 0; i < FONTS.size(); i++) {
            if (dc.getTextWidthInPixels(_text, FONTS[i]) <= w - 4 && dc.getFontHeight(FONTS[i]) <= h - top) {
                font = FONTS[i];
                break;
            }
        }
        dc.drawText(w / 2, top + (h - top) / 2, font, _text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
