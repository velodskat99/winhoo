import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

//! Data field: wind relative to the direction of travel, heading-up, over moving streaks.
class WindFieldView extends WatchUi.DataField {
    private var _wind as WindTracker;
    private var _streaks as StreakField;

    private var _unit as Number = Units.UNIT_KMH;
    private var _theme as Number = 0;
    private var _showStreaks as Boolean = true;

    private var _sHead as String;
    private var _sTail as String;
    private var _sCross as String;
    private var _sCalm as String;
    private var _sHeadShort as String;
    private var _sTailShort as String;
    private var _sCrossShort as String;
    private var _sFromLeft as String;
    private var _sFromRight as String;
    private var _sGust as String;
    private var _sWaiting as String;
    private var _sStartRiding as String;
    private var _sMinAgo as String;
    private var _sJustNow as String;

    function initialize() {
        DataField.initialize();
        _wind = new WindTracker();
        _streaks = new StreakField();
        _sHead = loadString(Rez.Strings.Head);
        _sTail = loadString(Rez.Strings.Tail);
        _sCross = loadString(Rez.Strings.Cross);
        _sCalm = loadString(Rez.Strings.Calm);
        _sHeadShort = loadString(Rez.Strings.HeadShort);
        _sTailShort = loadString(Rez.Strings.TailShort);
        _sCrossShort = loadString(Rez.Strings.CrossShort);
        _sFromLeft = loadString(Rez.Strings.FromLeft);
        _sFromRight = loadString(Rez.Strings.FromRight);
        _sGust = loadString(Rez.Strings.Gust);
        _sWaiting = loadString(Rez.Strings.Waiting);
        _sStartRiding = loadString(Rez.Strings.StartRiding);
        _sMinAgo = loadString(Rez.Strings.MinAgo);
        _sJustNow = loadString(Rez.Strings.JustNow);
        loadSettings();
    }

    private function loadString(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function loadSettings() as Void {
        _unit = Units.resolve(propertyNumber("speedUnit", Units.UNIT_AUTO));
        _theme = propertyNumber("theme", 0);
        _showStreaks = true;
        var streaks = Application.Properties.getValue("showStreaks");
        if (streaks instanceof Boolean) {
            _showStreaks = streaks as Boolean;
        }
    }

    private function propertyNumber(key as String, fallback as Number) as Number {
        var value = Application.Properties.getValue(key);
        return value instanceof Number ? value as Number : fallback;
    }

    //! Called once per second during the activity.
    function compute(info as Activity.Info) as Void {
        _wind.update(info);
    }

    //! Called about once per second while visible; every call moves the streaks one step.
    function onUpdate(dc as Graphics.Dc) as Void {
        var now = Time.now().value();
        var app = Application.getApp() as WindFieldApp;
        var reading = _wind.reading(app.windData, now);
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (h >= 300) {
            drawLarge(dc, reading, now, true);
        } else if (h >= 150 && w >= 140) {
            drawLarge(dc, reading, now, false);
        } else {
            drawSmall(dc, reading, now);
        }
    }

    //! [background, streak tail, streak middle, streak head, text, secondary text]
    private function palette() as Array<Number> {
        if (_theme == 1) {
            if (getBackgroundColor() == Graphics.COLOR_BLACK) {
                return [Graphics.COLOR_BLACK, 0x1E3A5A, 0x3D6E9E, 0x8DBDE3, Graphics.COLOR_WHITE, 0xAAAAAA];
            }
            return [Graphics.COLOR_WHITE, 0xCFE3F3, 0x8DBDE3, 0x2F7BBF, Graphics.COLOR_BLACK, 0x555555];
        }
        return [0x1172B6, 0x4F95CC, 0x8DBDE3, 0xFFFFFF, 0xFFFFFF, 0xD6E8F5];
    }

    private function kindLabel(kind as Number, short as Boolean) as String {
        if (kind == WindMath.KIND_HEAD) {
            return short ? _sHeadShort : _sHead;
        }
        if (kind == WindMath.KIND_TAIL) {
            return short ? _sTailShort : _sTail;
        }
        if (kind == WindMath.KIND_CROSS) {
            return short ? _sCrossShort : _sCross;
        }
        return _sCalm;
    }

    //! [chip background, chip text]
    private function chipColors(kind as Number) as Array<Number> {
        if (kind == WindMath.KIND_HEAD) {
            return [0xFAC775, 0x633806];
        }
        if (kind == WindMath.KIND_TAIL) {
            return [0x9FE1CB, 0x085041];
        }
        return [0xE6F1FB, 0x0C447C];
    }

    private function ageText(seconds as Number) as String {
        var minutes = seconds / 60;
        if (minutes < 1) {
            return _sJustNow;
        }
        return minutes.toString() + " " + _sMinAgo;
    }

    private function subLine(kind as Number, head as Float, cross as Float, gust as Float or Null) as String {
        var text = "";
        if (kind == WindMath.KIND_CROSS) {
            text = (head >= 0 ? _sHead : _sTail) + " " + Units.text(head, _unit);
        } else {
            text = _sCross + " " + (cross >= 0 ? _sFromRight : _sFromLeft) + " " + Units.text(cross, _unit);
        }
        if (gust != null) {
            text = text + " | " + _sGust + " " + Units.text(gust, _unit);
        }
        return text;
    }

    private function drawCentered(dc as Graphics.Dc, text as String, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL, text,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawLarge(dc as Graphics.Dc, reading as WindReading or Null, now as Number, full as Boolean) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var pal = palette();
        dc.setColor(pal[0], pal[0]);
        dc.clear();

        if (reading == null) {
            drawCentered(dc, _sWaiting, pal[4]);
            return;
        }
        var heading = _wind.headingDeg();
        var dir = reading.dir;
        if (heading == null || dir == null) {
            var speedOnly = Units.text(reading.spdKmh, _unit) + " " + Units.label(_unit);
            drawCentered(dc, heading == null ? speedOnly + "\n" + _sStartRiding : speedOnly, pal[4]);
            return;
        }

        var spd = reading.spdKmh;
        var rel = WindMath.relativeAngle(dir, heading);
        var head = WindMath.headComponent(spd, rel);
        var cross = WindMath.crossComponent(spd, rel);
        var kind = WindMath.classify(spd, head);

        if (_showStreaks) {
            var v = WindMath.streakVector(rel);
            _streaks.stepAndDraw(dc, v[0], v[1], spd, [pal[1], pal[2], pal[3]], 2);
        }

        var stale = WindState.isStale(reading, now);
        var x = 12;
        var y = full ? 14 : 8;

        var chipFont = Graphics.FONT_TINY;
        var label = kindLabel(kind, false);
        var chip = chipColors(kind);
        var th = dc.getFontHeight(chipFont);
        var tw = dc.getTextWidthInPixels(label, chipFont);
        dc.setColor(chip[0], Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, tw + 16, th + 4, (th + 4) / 2);
        dc.setColor(chip[1], Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + 8, y + 2, chipFont, label, Graphics.TEXT_JUSTIFY_LEFT);

        if (kind != WindMath.KIND_CALM) {
            var main = kind == WindMath.KIND_CROSS ? cross : head;
            var numFont = full ? Graphics.FONT_NUMBER_HOT : Graphics.FONT_NUMBER_MEDIUM;
            var num = Units.text(main, _unit);
            var ny = y + th + 10;
            var numH = dc.getFontHeight(numFont);
            dc.setColor(stale ? Graphics.COLOR_LT_GRAY : pal[4], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, ny, numFont, num, Graphics.TEXT_JUSTIFY_LEFT);
            var unitX = x + dc.getTextWidthInPixels(num, numFont) + 6;
            var unitY = ny + numH - dc.getFontHeight(Graphics.FONT_SMALL) - 6;
            dc.drawText(unitX, unitY, Graphics.FONT_SMALL, Units.label(_unit), Graphics.TEXT_JUSTIFY_LEFT);
            dc.setColor(stale ? Graphics.COLOR_LT_GRAY : pal[5], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, ny + numH, Graphics.FONT_SMALL, subLine(kind, head, cross, reading.gstKmh), Graphics.TEXT_JUSTIFY_LEFT);
        }

        if (full || h >= 220) {
            drawRider(dc, w / 2, h - (full ? 70 : 32), full ? 1.0 : 0.7, pal[4]);
        }

        if (full) {
            var foot = Graphics.FONT_XTINY;
            dc.setColor(stale ? Graphics.COLOR_LT_GRAY : pal[5], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, h - dc.getFontHeight(foot) - 6, foot, reading.attr + " | " + ageText(now - reading.t), Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    private function drawSmall(dc as Graphics.Dc, reading as WindReading or Null, now as Number) as Void {
        var bg = getBackgroundColor();
        var fg = bg == Graphics.COLOR_BLACK ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        dc.setColor(fg, bg);
        dc.clear();

        if (reading == null) {
            drawCentered(dc, "--", fg);
            return;
        }
        var heading = _wind.headingDeg();
        var dir = reading.dir;
        if (heading == null || dir == null) {
            drawCentered(dc, Units.text(reading.spdKmh, _unit) + " " + Units.label(_unit), fg);
            return;
        }

        var spd = reading.spdKmh;
        var rel = WindMath.relativeAngle(dir, heading);
        var head = WindMath.headComponent(spd, rel);
        var cross = WindMath.crossComponent(spd, rel);
        var kind = WindMath.classify(spd, head);
        var stale = WindState.isStale(reading, now);
        var color = stale ? Graphics.COLOR_LT_GRAY : fg;
        // Same wind vane as Zoom Page: triangle where the wind comes from, coloured by kind.
        var tri = WindVane.kindColor(kind);
        if (tri != null && stale) {
            tri = Graphics.COLOR_LT_GRAY;
        }

        var h = dc.getHeight();
        var size = h / 4;
        if (size > 18) {
            size = 18;
        }
        var cx = size + 6;
        var cy = h / 2;
        WindVane.draw(dc, cx, cy, size, rel, tri, color);
        var value = kind == WindMath.KIND_CROSS ? cross : head;
        var text = kindLabel(kind, true);
        if (kind != WindMath.KIND_CALM) {
            text = text + " " + Units.text(value, _unit);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + size + 8, cy, Graphics.FONT_MEDIUM, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Navigation-style chevron marking "you, heading up".
    private function drawRider(dc as Graphics.Dc, cx as Number, cy as Number, scale as Float, color as Number) as Void {
        var shape = [[0, -20], [14, 16], [0, 8], [-14, 16]];
        var points = [];
        for (var i = 0; i < shape.size(); i++) {
            points.add([cx + (shape[i][0] * scale).toNumber(), cy + (shape[i][1] * scale).toNumber()]);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(points);
    }
}
