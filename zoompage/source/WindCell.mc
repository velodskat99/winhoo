import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! What the wind cell shows: no reading ("n/a"), speed only (a reading without direction), a north-up
//! arrow (a direction but no heading yet) or a heading-up arrow.
module WindCellMode {
    const NONE = 0;
    const SPEED = 1;
    const NORTH = 2;
    const RELATIVE = 3;

    function of(reading as WindReading or Null, heading as Float or Null) as Number {
        if (reading == null) {
            return NONE;
        }
        if (reading.dir == null) {
            return SPEED;
        }
        return heading == null ? NORTH : RELATIVE;
    }
}

//! The Zoom Page wind cell shows the wind flow arrow and a wind component, or "無風" when calm.
//! A cell that spans its row adds "側風 從右 6 · 陣風 25 · Open-Meteo". The "streaks" style
//! draws the cell on the Wind Streaks blue background. Data older than 30 min turns the cell grey.
//! Before the ride has a heading the cell shows a north-up arrow with "N" and the wind speed;
//! with no weather reading it shows "n/a".
//!
//! The Edge VM stack is small (a ~40-local draw() plus the polygon digits overflowed it on Edge 1050),
//! so per-draw state lives in fields, the work is split into short helpers, and the big number is
//! returned to the caller as a BigDigits spec instead of being drawn from deep inside this class.
class WindCell {
    private const BLUE = 0x1172B6;
    private const PAD = 6;

    private var _streaks as StreakField;
    private var _streakStyle as Boolean = false;
    private var _unit as Number = Units.UNIT_KMH;
    private var _numFonts as Array<Graphics.FontType>;
    private var _sHead as String;
    private var _sTail as String;
    private var _sCross as String;
    private var _sCalm as String;
    private var _sFromLeft as String;
    private var _sFromRight as String;
    private var _sGust as String;

    private var _labelFont as Graphics.FontDefinition = Graphics.FONT_XTINY;
    private var _labelH as Number = 12;
    private var _halfH as Number = 20;

    // Per-draw state (see the class comment).
    private var _box as Array<Number> = [0, 0, 0, 0] as Array<Number>;
    private var _fg as Number = 0;
    private var _sub as Number = 0;
    private var _holes as Number = 0;
    private var _blue as Boolean = false;
    private var _stale as Boolean = false;
    private var _numBottom as Number = 0;
    private var _digitH as Number = 0;
    // Extra line of a full-row cell (text and the font that fits it), set by extraHeight().
    private var _extra as String = "";
    private var _extraFont as Graphics.FontDefinition = Graphics.FONT_XTINY;

    function initialize() {
        _streaks = new StreakField();
        _numFonts = [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD,
                     Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<Graphics.FontType>;
        _sHead = text(Rez.Strings.Head);
        _sTail = text(Rez.Strings.Tail);
        _sCross = text(Rez.Strings.Cross);
        _sCalm = text(Rez.Strings.Calm);
        _sFromLeft = text(Rez.Strings.FromLeft);
        _sFromRight = text(Rez.Strings.FromRight);
        _sGust = text(Rez.Strings.Gust);
    }

    private function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    //! streakStyle: the "Blue streaks" setting. unit: a Units.UNIT_* value (follows the device).
    function configure(streakStyle as Boolean, unit as Number) as Void {
        _streakStyle = streakStyle;
        _unit = unit;
    }

    function configurePage(labelFont as Graphics.FontDefinition, labelH as Number, halfH as Number) as Void {
        _labelFont = labelFont;
        _labelH = labelH;
        _halfH = halfH;
    }

    //! c = [x, y, w, h]. label: "WIND KPH" for the top-right corner.
    //! Draws everything except the big number and returns it as [x, y, text, height, colour, hole colour]
    //! for BigDigits.draw, or null when nothing is left to draw.
    //! (Style and unit come from configure(), which keeps the argument list short.)
    function draw(dc as Graphics.Dc, c as Array<Number>, reading as WindReading or Null, heading as Float or Null,
                  nowSec as Number, fullRow as Boolean, night as Boolean, label as CellTitle) as Array or Null {
        setColors(c, reading, nowSec, night);
        if (_blue) {
            dc.setColor(BLUE, BLUE);
            dc.fillRectangle(c[0], c[1], c[2], c[3]);
        }
        var mode = WindCellMode.of(reading, heading);
        var rel = 0.0;
        if (mode == WindCellMode.RELATIVE) {
            rel = WindMath.relativeAngle((reading as WindReading).dir as Number, heading as Float);
            if (_blue) {
                drawStreaks(dc, rel, (reading as WindReading).spdKmh);
            }
        }
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        label.draw(dc, c[1] + 2);

        var extraH = fullRow && mode == WindCellMode.RELATIVE ? extraHeight(dc, c, reading as WindReading, rel) : 0;
        var areaH = c[3] - extraH;
        var bottom = ZoomLayout.bottomPad(c[3]);
        _numBottom = c[1] + areaH - bottom;
        _digitH = ZoomLayout.cellDigitHeight(fullRow, c[2], areaH - _labelH - bottom, _halfH);
        if (extraH > 0) {
            dc.setColor(_sub, Graphics.COLOR_TRANSPARENT);
            dc.drawText(c[0] + PAD, c[1] + areaH, _extraFont, _extra, Graphics.TEXT_JUSTIFY_LEFT);
        }
        return drawReading(dc, reading, mode, rel, label);
    }

    private function setColors(c as Array<Number>, reading as WindReading or Null, nowSec as Number, night as Boolean) as Void {
        _box = c;
        _stale = reading != null && WindState.isStale(reading, nowSec);
        _blue = _streakStyle && reading != null && !_stale;
        _fg = _blue || night ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        _sub = _blue ? 0xD6E8F5 : (night ? 0xAAAAAA : 0x555555);
        if (_stale) {
            _fg = Graphics.COLOR_LT_GRAY;
            _sub = Graphics.COLOR_LT_GRAY;
        }
        // Counters of the big digits take the cell background.
        _holes = _blue ? BLUE : (night ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE);
    }

    private function drawStreaks(dc as Graphics.Dc, rel as Float, spd as Float) as Void {
        var v = WindMath.streakVector(rel);
        dc.setClip(_box[0], _box[1], _box[2], _box[3]);
        _streaks.stepAndDrawIn(dc, _box, v[0], v[1], spd, [0x4F95CC, 0x8DBDE3, 0xFFFFFF] as Array<Number>, 2);
        dc.clearClip();
    }

    private function drawReading(dc as Graphics.Dc, reading as WindReading or Null, mode as Number,
                                 rel as Float, label as CellTitle) as Array or Null {
        if (reading == null || mode == WindCellMode.SPEED) {
            var plain = reading == null ? FieldFormat.NO_DATA : Units.text(reading.spdKmh, _unit);
            var maxW = BigDigits.innerWidth(_box[2]);
            return numberSpec(dc, plain, BigDigits.fitTo(plain, _digitH, maxW), maxW);
        }

        var spd = reading.spdKmh;
        var strong = WindArrow.isStrong(spd);
        if (mode == WindCellMode.NORTH) {
            return arrowNumber(dc, WindArrow.flowDeg(reading.dir as Number), WindMath.KIND_CALM, true, strong,
                               Units.text(spd, _unit), label);
        }

        var head = WindMath.headComponent(spd, rel);
        var kind = WindMath.classify(spd, head);
        if (kind == WindMath.KIND_CALM) {
            // Calm is a word, so it takes the biggest text font that fits the number area (not a digit font).
            drawBottomText(dc, _sCalm, fitFont(dc, ZoomLayout.LABEL_FONTS, _sCalm, BigDigits.innerWidth(_box[2]),
                           _numBottom - (_box[1] + _labelH)), ZoomLayout.labelRight(_box[0], _box[2]));
            return null;
        }
        var num = Units.text(kind == WindMath.KIND_CROSS ? WindMath.crossComponent(spd, rel) : head, _unit);
        return arrowNumber(dc, WindArrow.flowDeg(rel), kind, false, strong, num, label);
    }

    private function arrowNumber(dc as Graphics.Dc, flow as Float, kind as Number, north as Boolean,
                                 strong as Boolean, num as String, label as CellTitle) as Array or Null {
        var b = WindArrow.box(_box[0], _box[1], _box[2], _labelH, _numBottom, _digitH);
        var s = WindArrow.drawSize(b[2]);
        if (s >= WindArrow.MIN_S) {
            dc.setColor(WindArrow.color(kind, north, _blue, _stale, _fg), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(WindArrow.points(b[0], b[1], s, flow, strong) as Array<Graphics.Point2D>);
            if (north) {
                drawNorthMark(dc, b[0], label);
            }
        }
        return numberSpec(dc, num, WindArrow.numberHeight(num, _digitH), BigDigits.width("88", _digitH));
    }

    private function drawNorthMark(dc as Graphics.Dc, cx as Number, label as CellTitle) as Void {
        // The N takes the page's title font, so it reads like the titles; nLeft keeps it clear of the title.
        var nW = dc.getTextWidthInPixels("N", _labelFont);
        var left = WindArrow.nLeft(cx, nW, _box[0], label.left);
        if (left != null) {
            dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left, _box[1] + 2, _labelFont, "N", Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    //! Builds the extra line into _extra, picks the biggest of SMALL / TINY / XTINY that fits the cell width
    //! and is at most a fifth of the cell height tall, and returns the height it needs (line plus 4 px).
    private function extraHeight(dc as Graphics.Dc, c as Array<Number>, reading as WindReading, rel as Float) as Number {
        _extra = extraLine(reading, rel);
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;
        var last = fonts.size() - 1;
        _extraFont = fonts[last];
        for (var i = 0; i < last; i++) {
            if (dc.getTextWidthInPixels(_extra, fonts[i]) <= c[2] - 2 * PAD && dc.getFontHeight(fonts[i]) <= c[3] / 5) {
                _extraFont = fonts[i];
                break;
            }
        }
        return dc.getFontHeight(_extraFont) + 4;
    }

    //! "側風 從右 6 · 陣風 25 · Open-Meteo": the component the big number does not show, gust, source.
    private function extraLine(reading as WindReading, rel as Float) as String {
        var spd = reading.spdKmh;
        var head = WindMath.headComponent(spd, rel);
        var cross = WindMath.crossComponent(spd, rel);
        var kind = WindMath.classify(spd, head);
        var line = _sCalm;
        if (kind == WindMath.KIND_CROSS) {
            line = (head >= 0 ? _sHead : _sTail) + " " + Units.text(head, _unit);
        } else if (kind != WindMath.KIND_CALM) {
            line = _sCross + " " + (cross >= 0 ? _sFromRight : _sFromLeft) + " " + Units.text(cross, _unit);
        }
        var gust = reading.gstKmh;
        if (gust != null) {
            line = line + " · " + _sGust + " " + Units.text(gust, _unit);
        }
        return line + " · " + reading.attr;
    }

    //! The value as [x, y, text, height, colour, hole colour] for BigDigits.draw. If it needs a
    //! system font, draw it here with the same right edge and baseline.
    private function numberSpec(dc as Graphics.Dc, text as String, h as Number, maxW as Number) as Array or Null {
        var right = ZoomLayout.labelRight(_box[0], _box[2]);
        if (BigDigits.supports(text) && h >= BigDigits.MIN_HEIGHT) {
            return [right - BigDigits.width(text, h), _numBottom - h, text, h, _fg, _holes];
        }
        var maxH = _numBottom - (_box[1] + _labelH);
        drawBottomText(dc, text, fitFont(dc, _numFonts, text, maxW, maxH), right);
        return null;
    }

    private function drawBottomText(dc as Graphics.Dc, text as String, font as Graphics.FontType, right as Number) as Void {
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(right, _numBottom - Graphics.getFontAscent(font), font, text, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    //! The first font in the list (biggest first) that fits the width and the height; SMALL when none does.
    private function fitFont(dc as Graphics.Dc, fonts as Array, text as String, maxW as Number, maxH as Number) as Graphics.FontType {
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i];
            if (dc.getTextWidthInPixels(text, f) <= maxW && dc.getFontHeight(f) * 0.8 <= maxH) {
                return f;
            }
        }
        return Graphics.FONT_SMALL;
    }
}
