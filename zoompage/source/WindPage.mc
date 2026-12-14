import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Layout choice and sizes for the wind page (pure, unit-tested).
module WindPageLayout {
    const SMALL = 0;
    const HALF = 1;
    const FULL = 2;

    //! Same thresholds as the Wind Streaks field: the full page from 300 px tall, the half page from
    //! 150 px tall and 140 px wide, the one-line wind vane below that.
    function layoutFor(w as Number, h as Number) as Number {
        if (h >= 300) {
            return FULL;
        }
        if (h >= 150 && w >= 140) {
            return HALF;
        }
        return SMALL;
    }

    //! Cap height of the big number: a fifth of the page when full, 30 % of it when half.
    function numberCap(boxH as Number, full as Boolean) as Number {
        return full ? boxH / 5 : boxH * 3 / 10;
    }

    //! Text fonts, biggest first. Each text starts at its own index and steps down until it fits.
    const TEXT_FONTS = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY,
                        Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;
    //! Where each text starts in TEXT_FONTS.
    const START_CHIP = 0;
    const START_LINE = 1;
    const START_UNIT = 1;
    const START_FOOT = 2;
    const START_MESSAGE = 0;

    //! Index of the first font from `start` on whose width and height fit; the last one when none does.
    function firstFit(widths as Array<Number>, heights as Array<Number>, start as Number, maxW as Number,
                      maxH as Number) as Number {
        for (var i = start; i < widths.size(); i++) {
            if (widths[i] <= maxW && heights[i] <= maxH) {
                return i;
            }
        }
        return widths.size() - 1;
    }

    //! Tallest text line: a ninth of the page, so the lines scale with the Edge screen.
    function lineBudget(boxH as Number) as Number {
        return boxH / 9;
    }

    //! Rider arrow scale: 1.0 on a 282 px wide full page (Edge 1040), 0.7 on a half page, growing
    //! with the width so it does not look lost on the 480 px Edges.
    function riderScale(w as Number, full as Boolean) as Float {
        var s = w / 282.0;
        return full ? s : 0.7 * s;
    }
}

//! The Wind Streaks page inside Winhoo, opened by tapping the wind cell. Same full / half / small
//! layouts as the Wind Streaks field (datafield/source/WindFieldView.mc, blue colours), drawn into a box
//! below the zone bar. The big number uses the polygon digits and is returned as a BigDigits spec for
//! ZoomPageView.onUpdate to draw: the Edge VM stack is small (see WindCell).
class WindPage {
    private const BLUE = 0x1172B6;
    private const TEXT = 0xFFFFFF;
    private const SUB = 0xD6E8F5;
    private const X = 12;

    private var _streaks as StreakField;
    private var _unit as Number = Units.UNIT_KMH;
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

    // Per-draw state, kept in fields to keep the frames small.
    private var _stale as Boolean = false;
    private var _numBottom as Number = 0;

    function initialize() {
        _streaks = new StreakField();
        _sHead = text(Rez.Strings.Head);
        _sTail = text(Rez.Strings.Tail);
        _sCross = text(Rez.Strings.Cross);
        _sCalm = text(Rez.Strings.Calm);
        _sHeadShort = text(Rez.Strings.HeadShort);
        _sTailShort = text(Rez.Strings.TailShort);
        _sCrossShort = text(Rez.Strings.CrossShort);
        _sFromLeft = text(Rez.Strings.FromLeft);
        _sFromRight = text(Rez.Strings.FromRight);
        _sGust = text(Rez.Strings.Gust);
        _sWaiting = text(Rez.Strings.Waiting);
        _sStartRiding = text(Rez.Strings.StartRiding);
        _sMinAgo = text(Rez.Strings.MinAgo);
        _sJustNow = text(Rez.Strings.JustNow);
    }

    private function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    //! unit: a Units.UNIT_* value (follows the device).
    function configure(unit as Number) as Void {
        _unit = unit;
    }

    //! box = [x, y, w, h]. night: device background is black (used by the small layout only; the
    //! full and half pages are always blue). Returns [x, y, text, height, colour, hole colour] for
    //! BigDigits.draw, or null when nothing is left to draw.
    function draw(dc as Graphics.Dc, box as Array<Number>, reading as WindReading or Null, heading as Float or Null,
                  nowSec as Number, night as Boolean) as Array or Null {
        var layout = WindPageLayout.layoutFor(box[2], box[3]);
        if (layout == WindPageLayout.SMALL) {
            drawSmall(dc, box, reading, heading, nowSec, night);
            return null;
        }
        dc.setColor(BLUE, BLUE);
        dc.fillRectangle(box[0], box[1], box[2], box[3]);
        if (reading == null) {
            centered(dc, box, _sWaiting, TEXT, messageFont(dc, box, _sWaiting));
            return null;
        }
        var dir = reading.dir;
        if (heading == null || dir == null) {
            var speed = Units.text(reading.spdKmh, _unit) + " " + Units.label(_unit);
            var msg = heading == null ? speed + "\n" + _sStartRiding : speed;
            centered(dc, box, msg, TEXT, messageFont(dc, box, msg));
            return null;
        }
        var rel = WindMath.relativeAngle(dir as Number, heading);
        var v = WindMath.streakVector(rel);
        dc.setClip(box[0], box[1], box[2], box[3]);
        _streaks.stepAndDrawIn(dc, box, v[0], v[1], reading.spdKmh, [0x4F95CC, 0x8DBDE3, 0xFFFFFF] as Array<Number>, 2);
        dc.clearClip();
        return drawLarge(dc, box, reading, rel, nowSec, layout == WindPageLayout.FULL);
    }

    //! Chip ("逆風"), big number and unit, the other component and gust, rider arrow, source and age.
    private function drawLarge(dc as Graphics.Dc, box as Array<Number>, reading as WindReading, rel as Float,
                               nowSec as Number, full as Boolean) as Array or Null {
        var spd = reading.spdKmh;
        var head = WindMath.headComponent(spd, rel);
        var cross = WindMath.crossComponent(spd, rel);
        var kind = WindMath.classify(spd, head);
        _stale = WindState.isStale(reading, nowSec);
        var x = box[0] + X;
        var y = box[1] + (full ? 14 : 8);
        var line = WindPageLayout.lineBudget(box[3]);
        var chipH = drawChip(dc, x, y, kind, box[2] / 2, line);
        if (full || box[3] >= 220) {
            var s = WindPageLayout.riderScale(box[2], full);
            var lift = (full ? 70 : 32) * box[2] / 282;
            drawRider(dc, box[0] + box[2] / 2, box[1] + box[3] - lift, s, TEXT);
        }
        if (full) {
            var footText = reading.attr + " | " + ageText(nowSec - reading.t);
            var foot = pick(dc, footText, WindPageLayout.START_FOOT, box[2] - 2 * X, line * 3 / 4);
            dc.setColor(_stale ? Graphics.COLOR_LT_GRAY : SUB, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, box[1] + box[3] - dc.getFontHeight(foot) - 6, foot, footText, Graphics.TEXT_JUSTIFY_LEFT);
        }
        if (kind == WindMath.KIND_CALM) {
            return null;
        }
        var num = Units.text(kind == WindMath.KIND_CROSS ? cross : head, _unit);
        var spec = numberSpec(dc, box, [x, y + chipH + (full ? 14 : 8)] as Array<Number>, num, full);
        var sub = subLine(kind, head, cross, reading.gstKmh);
        dc.setColor(_stale ? Graphics.COLOR_LT_GRAY : SUB, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, _numBottom + (full ? 12 : 6), pick(dc, sub, WindPageLayout.START_LINE, box[2] - 2 * X, line),
                    sub, Graphics.TEXT_JUSTIFY_LEFT);
        return spec;
    }

    //! The number with its top-left corner at at = [x, y] and the unit to its right on the same baseline.
    //! Returns the BigDigits spec, or null after drawing it with a system font when the polygon digits
    //! would be too small. Sets _numBottom.
    private function numberSpec(dc as Graphics.Dc, box as Array<Number>, at as Array<Number>, num as String,
                                full as Boolean) as Array or Null {
        var color = _stale ? Graphics.COLOR_LT_GRAY : TEXT;
        var unit = Units.label(_unit);
        var uf = pick(dc, unit, WindPageLayout.START_UNIT, box[2] / 4, WindPageLayout.lineBudget(box[3]));
        var unitW = dc.getTextWidthInPixels(unit, uf);
        var cap = WindPageLayout.numberCap(box[3], full);
        var byWidth = BigDigits.heightForWidth(num, box[2] - 2 * X - unitW - 6);
        if (byWidth < cap) {
            cap = byWidth;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (BigDigits.supports(num) && cap >= BigDigits.MIN_HEIGHT) {
            dc.drawText(at[0] + BigDigits.width(num, cap) + 6, at[1] + cap - Graphics.getFontAscent(uf),
                        uf, unit, Graphics.TEXT_JUSTIFY_LEFT);
            _numBottom = at[1] + cap;
            return [at[0], at[1], num, cap, color, BLUE];
        }
        var font = full ? Graphics.FONT_NUMBER_HOT : Graphics.FONT_NUMBER_MEDIUM;
        var fh = dc.getFontHeight(font);
        dc.drawText(at[0], at[1], font, num, Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(at[0] + dc.getTextWidthInPixels(num, font) + 6, at[1] + fh - dc.getFontHeight(uf) - 6,
                    uf, unit, Graphics.TEXT_JUSTIFY_LEFT);
        _numBottom = at[1] + fh;
        return null;
    }

    //! Rounded label in the wind kind's colours. Returns its height.
    private function drawChip(dc as Graphics.Dc, x as Number, y as Number, kind as Number, maxW as Number,
                              maxH as Number) as Number {
        var label = kind == WindMath.KIND_HEAD ? _sHead : (kind == WindMath.KIND_TAIL ? _sTail
                    : (kind == WindMath.KIND_CROSS ? _sCross : _sCalm));
        var bg = 0xE6F1FB;
        var fg = 0x0C447C;
        if (kind == WindMath.KIND_HEAD) {
            bg = 0xFAC775;
            fg = 0x633806;
        } else if (kind == WindMath.KIND_TAIL) {
            bg = 0x9FE1CB;
            fg = 0x085041;
        }
        var font = pick(dc, label, WindPageLayout.START_CHIP, maxW - 16, maxH);
        var th = dc.getFontHeight(font);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, dc.getTextWidthInPixels(label, font) + 16, th + 4, (th + 4) / 2);
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + 8, y + 2, font, label, Graphics.TEXT_JUSTIFY_LEFT);
        return th + 4;
    }

    //! "側風 從右 6 | 陣風 25": the component the big number does not show, then the gust.
    private function subLine(kind as Number, head as Float, cross as Float, gust as Float or Null) as String {
        var line = "";
        if (kind == WindMath.KIND_CROSS) {
            line = (head >= 0 ? _sHead : _sTail) + " " + Units.text(head, _unit);
        } else {
            line = _sCross + " " + (cross >= 0 ? _sFromRight : _sFromLeft) + " " + Units.text(cross, _unit);
        }
        if (gust != null) {
            line = line + " | " + _sGust + " " + Units.text(gust, _unit);
        }
        return line;
    }

    private function ageText(seconds as Number) as String {
        var minutes = seconds / 60;
        return minutes < 1 ? _sJustNow : minutes.toString() + " " + _sMinAgo;
    }

    //! The font for a centred message on the full / half page: the biggest that fits the width (its widest
    //! line) and a line of the page.
    private function messageFont(dc as Graphics.Dc, box as Array<Number>, line as String) as Graphics.FontDefinition {
        return pick(dc, line, WindPageLayout.START_MESSAGE, box[2] - 2 * X, WindPageLayout.lineBudget(box[3]) * 3 / 2);
    }

    //! The biggest font of TEXT_FONTS from `start` on that fits maxW (the widest line of the text) and maxH.
    private function pick(dc as Graphics.Dc, text as String, start as Number, maxW as Number,
                          maxH as Number) as Graphics.FontDefinition {
        var fonts = WindPageLayout.TEXT_FONTS;
        var widths = [] as Array<Number>;
        var heights = [] as Array<Number>;
        for (var i = 0; i < fonts.size(); i++) {
            widths.add(widest(dc, text, fonts[i]));
            heights.add(dc.getFontHeight(fonts[i]));
        }
        return fonts[WindPageLayout.firstFit(widths, heights, start, maxW, maxH)];
    }

    private function widest(dc as Graphics.Dc, text as String, font as Graphics.FontDefinition) as Number {
        var cut = text.find("\n");
        if (cut == null) {
            return dc.getTextWidthInPixels(text, font);
        }
        var a = dc.getTextWidthInPixels(text.substring(0, cut), font);
        var b = dc.getTextWidthInPixels(text.substring(cut + 1, text.length()), font);
        return a > b ? a : b;
    }

    private function centered(dc as Graphics.Dc, box as Array<Number>, line as String, color as Number,
                              font as Graphics.FontDefinition) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(box[0] + box[2] / 2, box[1] + box[3] / 2, font, line,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Small fields: the wind vane and "逆 13" on the device colours, like the Wind Streaks field.
    private function drawSmall(dc as Graphics.Dc, box as Array<Number>, reading as WindReading or Null,
                               heading as Float or Null, nowSec as Number, night as Boolean) as Void {
        var fg = night ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        if (reading == null) {
            centered(dc, box, "--", fg, Graphics.FONT_SMALL);
            return;
        }
        var dir = reading.dir;
        if (heading == null || dir == null) {
            centered(dc, box, Units.text(reading.spdKmh, _unit) + " " + Units.label(_unit), fg, Graphics.FONT_SMALL);
            return;
        }
        var spd = reading.spdKmh;
        var rel = WindMath.relativeAngle(dir as Number, heading);
        var head = WindMath.headComponent(spd, rel);
        var kind = WindMath.classify(spd, head);
        var stale = WindState.isStale(reading, nowSec);
        var color = stale ? Graphics.COLOR_LT_GRAY : fg;
        var tri = WindVane.kindColor(kind);
        if (tri != null && stale) {
            tri = Graphics.COLOR_LT_GRAY;
        }
        var size = box[3] / 4 > 18 ? 18 : box[3] / 4;
        var cx = box[0] + size + 6;
        var cy = box[1] + box[3] / 2;
        WindVane.draw(dc, cx, cy, size, rel, tri, color);
        var line = kind == WindMath.KIND_HEAD ? _sHeadShort : (kind == WindMath.KIND_TAIL ? _sTailShort
                   : (kind == WindMath.KIND_CROSS ? _sCrossShort : _sCalm));
        if (kind != WindMath.KIND_CALM) {
            line = line + " " + Units.text(kind == WindMath.KIND_CROSS ? WindMath.crossComponent(spd, rel) : head, _unit);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + size + 8, cy, Graphics.FONT_MEDIUM, line, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Navigation-style chevron marking "you, heading up".
    private function drawRider(dc as Graphics.Dc, cx as Number, cy as Number, scale as Float, color as Number) as Void {
        var shape = [[0, -20], [14, 16], [0, 8], [-14, 16]];
        var points = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < shape.size(); i++) {
            points.add([cx + (shape[i][0] * scale).toNumber(), cy + (shape[i][1] * scale).toNumber()]);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(points);
    }
}
